#requires -Version 5.1
<#
.SYNOPSIS
    Bundles all Rush Luau modules under src/ into a single self-contained script dist/rush_hub.luau.
.DESCRIPTION
    Discovers all src/**/*.luau files (excluding src/main.luau), validates Luau syntax/block balance
    for each source file and the final bundle, wraps each module into a cached module registry with
    folder/init aliases (e.g. ui/init -> ui), and appends src/main.luau inside a scoped do ... end block.
#>
[CmdletBinding()]
param(
    [string]$RootDir = "",
    [string]$OutputFile = "",
    [switch]$Strict
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($RootDir)) {
    $scriptDir = $PSScriptRoot
    if ([string]::IsNullOrWhiteSpace($scriptDir) -and $MyInvocation.MyCommand.Path) {
        $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    }
    if (-not [string]::IsNullOrWhiteSpace($scriptDir)) {
        $RootDir = Split-Path -Parent $scriptDir
    } else {
        $RootDir = (Get-Location).Path
    }
}
$RootDir = (Resolve-Path -LiteralPath $RootDir).Path
$SrcDir = Join-Path $RootDir "src"
$MainFile = Join-Path $SrcDir "main.luau"
if ([string]::IsNullOrWhiteSpace($OutputFile)) {
    $OutputFile = Join-Path (Join-Path $RootDir "dist") "rush_hub.luau"
} elseif (-not [System.IO.Path]::IsPathRooted($OutputFile)) {
    $OutputFile = Join-Path $RootDir $OutputFile
}

if (-not (Test-Path -LiteralPath $SrcDir -PathType Container)) {
    throw "Source directory not found: $SrcDir"
}
if (-not (Test-Path -LiteralPath $MainFile -PathType Leaf)) {
    throw "Entry file not found: $MainFile"
}

# Compile fast Luau lexer/balance validator once per PowerShell session
if (-not ("RushLuauValidator" -as [type])) {
    Add-Type -Language CSharp -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Text;

public class RushValidationResult
{
    public bool IsValid;
    public List<string> Errors = new List<string>();
    public List<string> Warnings = new List<string>();
}

public static class RushLuauValidator
{
    private class DelimEntry
    {
        public char Char;
        public int Line;
    }

    private class BlockEntry
    {
        public string Kind;
        public int Line;
        public int DelimDepth;
        public bool SawElse;
    }

    private static readonly HashSet<string> ExprPrefixTokens = new HashSet<string>
    {
        "return", "and", "or", "not", "if", "elseif", "while", "until", "in",
        "=", "(", "[", "{", ",", "+", "-", "*", "/", "//", "%", "^", "..",
        "==", "~=", "<", "<=", ">", ">=", "+=", "-=", "*=", "/=", "//=", "%=", "^=", "..=", "#"
    };

    private static readonly HashSet<string> StmtBoundaryKeywords = new HashSet<string>
    {
        "local", "for", "while", "repeat", "break", "continue", "return"
    };

    private static bool IsIdentStart(char c)
    {
        return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_';
    }

    private static bool IsIdentPart(char c)
    {
        return IsIdentStart(c) || (c >= '0' && c <= '9');
    }

    private static int MatchLongBracketOpen(string src, int pos)
    {
        if (pos >= src.Length || src[pos] != '[') return -1;
        int i = pos + 1;
        int eq = 0;
        while (i < src.Length && src[i] == '=')
        {
            eq++;
            i++;
        }
        if (i < src.Length && src[i] == '[')
        {
            return eq;
        }
        return -1;
    }

    private static int ConsumeLongBracket(string src, int pos, int eqCount, ref int line)
    {
        // pos points at first '['
        int i = pos + 2 + eqCount;
        while (i < src.Length)
        {
            if (src[i] == '\n')
            {
                line++;
                i++;
                continue;
            }
            if (src[i] == ']')
            {
                int j = i + 1;
                int count = 0;
                while (j < src.Length && src[j] == '=' && count < eqCount)
                {
                    count++;
                    j++;
                }
                if (count == eqCount && j < src.Length && src[j] == ']')
                {
                    return j + 1;
                }
            }
            i++;
        }
        return -1;
    }

    private static void PopTrailingIfExpr(Stack<BlockEntry> blocks, int minDelimDepth, bool popAll)
    {
        while (blocks.Count > 0 && blocks.Peek().Kind == "if_expr")
        {
            if (!popAll && blocks.Peek().DelimDepth > minDelimDepth)
            {
                break;
            }
            blocks.Pop();
        }
    }

    public static RushValidationResult Validate(string source, string fileLabel)
    {
        var result = new RushValidationResult { IsValid = true };
        var delims = new Stack<DelimEntry>();
        var blocks = new Stack<BlockEntry>();
        var interpDepths = new Stack<int>();

        int i = 0;
        int n = source.Length;
        int line = 1;
        string prevToken = "";

        while (i < n)
        {
            char c = source[i];

            if (c == '\n')
            {
                line++;
                i++;
                continue;
            }
            if (c == ' ' || c == '\t' || c == '\r' || c == '\f' || c == '\v')
            {
                i++;
                continue;
            }

            // Comments
            if (c == '-' && i + 1 < n && source[i + 1] == '-')
            {
                int startLine = line;
                int eq = MatchLongBracketOpen(source, i + 2);
                if (eq >= 0)
                {
                    int next = ConsumeLongBracket(source, i + 2, eq, ref line);
                    if (next < 0)
                    {
                        result.IsValid = false;
                        result.Errors.Add(string.Format("{0}:{1}: Unclosed long comment", fileLabel, startLine));
                        return result;
                    }
                    i = next;
                }
                else
                {
                    i += 2;
                    while (i < n && source[i] != '\n') i++;
                }
                continue;
            }

            // Quoted strings
            if (c == '"' || c == '\'')
            {
                char quote = c;
                int startLine = line;
                i++;
                bool closed = false;
                while (i < n)
                {
                    char sc = source[i];
                    if (sc == '\\')
                    {
                        if (i + 1 < n && source[i + 1] == '\n')
                        {
                            line++;
                        }
                        i += 2;
                        continue;
                    }
                    if (sc == '\n')
                    {
                        result.IsValid = false;
                        result.Errors.Add(string.Format("{0}:{1}: Unterminated string literal before newline", fileLabel, startLine));
                        return result;
                    }
                    if (sc == quote)
                    {
                        i++;
                        closed = true;
                        break;
                    }
                    i++;
                }
                if (!closed)
                {
                    result.IsValid = false;
                    result.Errors.Add(string.Format("{0}:{1}: Unclosed string literal", fileLabel, startLine));
                    return result;
                }
                prevToken = "<string>";
                continue;
            }

            // Backtick interpolated strings
            if (c == '`')
            {
                int startLine = line;
                i++;
                bool enteredInterp = false;
                bool closed = false;
                while (i < n)
                {
                    char sc = source[i];
                    if (sc == '\\')
                    {
                        if (i + 1 < n && source[i + 1] == '\n') line++;
                        i += 2;
                        continue;
                    }
                    if (sc == '\n')
                    {
                        line++;
                        i++;
                        continue;
                    }
                    if (sc == '{')
                    {
                        interpDepths.Push(delims.Count);
                        i++;
                        enteredInterp = true;
                        prevToken = "{";
                        break;
                    }
                    if (sc == '`')
                    {
                        i++;
                        closed = true;
                        break;
                    }
                    i++;
                }
                if (!enteredInterp && !closed)
                {
                    result.IsValid = false;
                    result.Errors.Add(string.Format("{0}:{1}: Unclosed interpolated string literal", fileLabel, startLine));
                    return result;
                }
                if (closed)
                {
                    prevToken = "<string>";
                }
                continue;
            }

            // Long bracket strings
            if (c == '[')
            {
                int eq = MatchLongBracketOpen(source, i);
                if (eq >= 0)
                {
                    int startLine = line;
                    int next = ConsumeLongBracket(source, i, eq, ref line);
                    if (next < 0)
                    {
                        result.IsValid = false;
                        result.Errors.Add(string.Format("{0}:{1}: Unclosed long string literal", fileLabel, startLine));
                        return result;
                    }
                    i = next;
                    prevToken = "<string>";
                    continue;
                }
            }

            // Resume interpolated string when closing brace matches interpolation start
            if (c == '}' && interpDepths.Count > 0 && delims.Count == interpDepths.Peek())
            {
                interpDepths.Pop();
                PopTrailingIfExpr(blocks, delims.Count, false);
                int startLine = line;
                i++;
                bool reEnteredInterp = false;
                bool closed = false;
                while (i < n)
                {
                    char sc = source[i];
                    if (sc == '\\')
                    {
                        if (i + 1 < n && source[i + 1] == '\n') line++;
                        i += 2;
                        continue;
                    }
                    if (sc == '\n')
                    {
                        line++;
                        i++;
                        continue;
                    }
                    if (sc == '{')
                    {
                        interpDepths.Push(delims.Count);
                        i++;
                        reEnteredInterp = true;
                        prevToken = "{";
                        break;
                    }
                    if (sc == '`')
                    {
                        i++;
                        closed = true;
                        break;
                    }
                    i++;
                }
                if (!reEnteredInterp && !closed)
                {
                    result.IsValid = false;
                    result.Errors.Add(string.Format("{0}:{1}: Unclosed interpolated string literal after interpolation", fileLabel, startLine));
                    return result;
                }
                if (closed)
                {
                    prevToken = "<string>";
                }
                continue;
            }

            // Opening delimiters
            if (c == '(' || c == '[' || c == '{')
            {
                delims.Push(new DelimEntry { Char = c, Line = line });
                prevToken = c.ToString();
                i++;
                continue;
            }

            // Closing delimiters
            if (c == ')' || c == ']' || c == '}')
            {
                char expected = c == ')' ? '(' : (c == ']' ? '[' : '{');
                if (delims.Count == 0)
                {
                    result.IsValid = false;
                    result.Errors.Add(string.Format("{0}:{1}: Unexpected closing '{2}' with no matching '{3}'", fileLabel, line, c, expected));
                    return result;
                }
                var top = delims.Pop();
                if (top.Char != expected)
                {
                    result.IsValid = false;
                    result.Errors.Add(string.Format("{0}:{1}: Mismatched closing '{2}' (opened '{3}' at line {4})", fileLabel, line, c, top.Char, top.Line));
                    return result;
                }
                PopTrailingIfExpr(blocks, delims.Count, false);
                prevToken = c.ToString();
                i++;
                continue;
            }

            // Identifiers & Keywords
            if (IsIdentStart(c))
            {
                int start = i;
                while (i < n && IsIdentPart(source[i])) i++;
                string word = source.Substring(start, i - start);
                bool isProperty = (prevToken == "." || prevToken == ":");

                if (!isProperty)
                {
                    if (StmtBoundaryKeywords.Contains(word))
                    {
                        PopTrailingIfExpr(blocks, delims.Count, false);
                    }

                    if (word == "function")
                    {
                        blocks.Push(new BlockEntry { Kind = "function", Line = line, DelimDepth = delims.Count });
                    }
                    else if (word == "do")
                    {
                        PopTrailingIfExpr(blocks, delims.Count, false);
                        blocks.Push(new BlockEntry { Kind = "do", Line = line, DelimDepth = delims.Count });
                    }
                    else if (word == "repeat")
                    {
                        blocks.Push(new BlockEntry { Kind = "repeat", Line = line, DelimDepth = delims.Count });
                    }
                    else if (word == "until")
                    {
                        PopTrailingIfExpr(blocks, delims.Count, false);
                        if (blocks.Count == 0 || blocks.Peek().Kind != "repeat")
                        {
                            result.IsValid = false;
                            result.Errors.Add(string.Format("{0}:{1}: Unexpected 'until' without matching 'repeat'", fileLabel, line));
                        }
                        else
                        {
                            blocks.Pop();
                        }
                    }
                    else if (word == "if")
                    {
                        bool isExpr = ExprPrefixTokens.Contains(prevToken);
                        if (!isExpr && (prevToken == "then" || prevToken == "else") && blocks.Count > 0 && blocks.Peek().Kind == "if_expr")
                        {
                            isExpr = true;
                        }
                        if (isExpr)
                        {
                            blocks.Push(new BlockEntry { Kind = "if_expr", Line = line, DelimDepth = delims.Count, SawElse = false });
                        }
                        else
                        {
                            PopTrailingIfExpr(blocks, delims.Count, false);
                            blocks.Push(new BlockEntry { Kind = "if_stmt", Line = line, DelimDepth = delims.Count });
                        }
                    }
                    else if (word == "else")
                    {
                        while (blocks.Count > 0 && blocks.Peek().Kind == "if_expr" && blocks.Peek().SawElse)
                        {
                            blocks.Pop();
                        }
                        if (blocks.Count > 0 && blocks.Peek().Kind == "if_expr")
                        {
                            blocks.Peek().SawElse = true;
                        }
                    }
                    else if (word == "elseif")
                    {
                        while (blocks.Count > 0 && blocks.Peek().Kind == "if_expr" && blocks.Peek().SawElse)
                        {
                            blocks.Pop();
                        }
                    }
                    else if (word == "end")
                    {
                        PopTrailingIfExpr(blocks, delims.Count, false);
                        if (blocks.Count == 0)
                        {
                            result.IsValid = false;
                            result.Errors.Add(string.Format("{0}:{1}: Unexpected 'end' with no matching open block", fileLabel, line));
                        }
                        else
                        {
                            var b = blocks.Pop();
                            if (b.Kind == "repeat")
                            {
                                result.IsValid = false;
                                result.Errors.Add(string.Format("{0}:{1}: Found 'end' where 'until' was expected for 'repeat' at line {2}", fileLabel, line, b.Line));
                            }
                        }
                    }
                }

                prevToken = word;
                continue;
            }

            // Numbers
            if (c >= '0' && c <= '9')
            {
                while (i < n && (IsIdentPart(source[i]) || source[i] == '.')) i++;
                prevToken = "<number>";
                continue;
            }

            // Multi-character operators & punctuation
            if (i + 2 < n && source[i] == '.' && source[i + 1] == '.' && source[i + 2] == '.')
            {
                prevToken = "...";
                i += 3;
                continue;
            }
            if (i + 2 < n && source[i] == '/' && source[i + 1] == '/' && source[i + 2] == '=')
            {
                prevToken = "//=";
                i += 3;
                continue;
            }
            if (i + 2 < n && source[i] == '.' && source[i + 1] == '.' && source[i + 2] == '=')
            {
                prevToken = "..=";
                i += 3;
                continue;
            }
            if (i + 1 < n)
            {
                string two = source.Substring(i, 2);
                if (two == "==" || two == "~=" || two == "<=" || two == ">=" || two == ".." || two == "//" ||
                    two == "+=" || two == "-=" || two == "*=" || two == "/=" || two == "%=" || two == "^=" ||
                    two == "::" || two == "->")
                {
                    prevToken = two;
                    i += 2;
                    continue;
                }
            }

            if (c == ';' || c == ',')
            {
                PopTrailingIfExpr(blocks, delims.Count, false);
            }

            prevToken = c.ToString();
            i++;
        }

        if (interpDepths.Count > 0)
        {
            result.IsValid = false;
            result.Errors.Add(string.Format("{0}: Unclosed interpolated string brace expression", fileLabel));
        }

        while (delims.Count > 0)
        {
            var d = delims.Pop();
            result.IsValid = false;
            result.Errors.Add(string.Format("{0}:{1}: Unclosed delimiter '{2}'", fileLabel, d.Line, d.Char));
        }

        PopTrailingIfExpr(blocks, 0, true);
        while (blocks.Count > 0)
        {
            var b = blocks.Pop();
            if (b.Kind == "if_expr")
            {
                continue;
            }
            result.IsValid = false;
            result.Errors.Add(string.Format("{0}:{1}: Unclosed '{2}' block", fileLabel, b.Line, b.Kind));
        }

        return result;
    }
}
'@
}

function Read-LuauNormalized {
    param([Parameter(Mandatory = $true)][string]$FilePath)
    $raw = [System.IO.File]::ReadAllText($FilePath, [System.Text.Encoding]::UTF8)
    if ($raw.Length -gt 0 -and $raw[0] -eq [char]0xFEFF) {
        $raw = $raw.Substring(1)
    }
    $raw = $raw.Replace("`r`n", "`n").Replace("`r", "`n")
    return $raw
}

# Discover all module files under src/**/*.luau excluding src/main.luau
$srcPrefix = $SrcDir.TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
$mainFullPath = (Resolve-Path -LiteralPath $MainFile).Path

$moduleFiles = @(
    Get-ChildItem -LiteralPath $SrcDir -Recurse -File -Filter "*.luau" |
        Where-Object { $_.FullName -ne $mainFullPath } |
        ForEach-Object {
            $rel = $_.FullName.Substring($srcPrefix.Length).Replace('\', '/')
            $modName = $rel -replace '\.luau$', ''
            [PSCustomObject]@{
                FullName = $_.FullName
                RelPath  = $rel
                ModName  = $modName
            }
        } |
        Sort-Object -Property ModName
)

$validationErrors = New-Object System.Collections.Generic.List[string]
$moduleSources = @{}

foreach ($mod in $moduleFiles) {
    $srcText = Read-LuauNormalized -FilePath $mod.FullName
    $moduleSources[$mod.ModName] = $srcText
    $res = [RushLuauValidator]::Validate($srcText, "src/$($mod.RelPath)")
    if (-not $res.IsValid) {
        foreach ($err in $res.Errors) {
            $validationErrors.Add($err)
        }
    }
}

$mainSource = Read-LuauNormalized -FilePath $mainFullPath
$mainRes = [RushLuauValidator]::Validate($mainSource, "src/main.luau")
if (-not $mainRes.IsValid) {
    foreach ($err in $mainRes.Errors) {
        $validationErrors.Add($err)
    }
}

if ($validationErrors.Count -gt 0) {
    Write-Host "[Rush Build] Luau syntax/balance validation FAILED ($($validationErrors.Count) error(s)):" -ForegroundColor Red
    foreach ($err in $validationErrors) {
        Write-Host "  - $err" -ForegroundColor Red
    }
    exit 1
}

# Assemble self-contained bundle
$sb = New-Object System.Text.StringBuilder
$currentLine = 1
$moduleMap = New-Object System.Collections.Generic.List[object]

function Append-Block {
    param([string]$Text)
    [void]$sb.Append($Text)
    $newlines = 0
    for ($idx = 0; $idx -lt $Text.Length; $idx++) {
        if ($Text[$idx] -eq "`n") { $newlines++ }
    }
    $script:currentLine += $newlines
}

$timestampUtc = [DateTime]::UtcNow.ToString("yyyy-MM-dd HH:mm:ss 'UTC'")

$header = @"
-- ============================================================================
-- Rush Hub | Self-Contained Client-Only Luau Bundle
-- Built: $timestampUtc
-- Modules: $($moduleFiles.Count) (+ src/main.luau entry)
-- Strict Client-Only: Visuals, UI Studio & Client-Only Skin/Wrap Display
-- ============================================================================

local __MODULES = {}
local __ALIASES = {}
local __CACHE = {}
local __LOADING = {}
local __NIL_SENTINEL = {}

local function __NORMALIZE(name)
	local key = tostring(name or "")
	key = string.gsub(key, "\\", "/")
	key = string.gsub(key, "^%./+", "")
	key = string.gsub(key, "%.luau$", "")
	key = string.gsub(key, "/+$", "")
	return key
end

local function __REQUIRE(name)
	local key = __NORMALIZE(name)
	local resolved = __ALIASES[key] or key
	if not __MODULES[resolved] and __MODULES[resolved .. "/init"] then
		resolved = resolved .. "/init"
	end

	local factory = __MODULES[resolved]
	if not factory then
		error(string.format("[Rush] Module not found: '%s' (resolved: '%s')", tostring(name), tostring(resolved)), 2)
	end

	local cached = __CACHE[resolved]
	if cached ~= nil then
		if cached == __NIL_SENTINEL then
			return nil
		end
		return cached
	end

	if __LOADING[resolved] then
		error(string.format("[Rush] Circular module dependency detected: '%s'", tostring(resolved)), 2)
	end

	__LOADING[resolved] = true
	local ok, result = xpcall(function()
		return factory(__REQUIRE)
	end, function(err)
		if debug and debug.traceback then
			return debug.traceback(tostring(err), 2)
		end
		return tostring(err)
	end)
	__LOADING[resolved] = nil

	if not ok then
		error(string.format("[Rush] Error loading module '%s':\n%s", tostring(resolved), tostring(result)), 2)
	end

	if result == nil then
		__CACHE[resolved] = __NIL_SENTINEL
	else
		__CACHE[resolved] = result
	end
	return result
end

_G.__RUSH_REQUIRE = __REQUIRE

"@

Append-Block ($header.Replace("`r`n", "`n").Replace("`r", "`n"))

foreach ($mod in $moduleFiles) {
    $modName = $mod.ModName
    $escapedKey = $modName.Replace("\", "\\").Replace('"', '\"')
    $srcText = $moduleSources[$modName]

    Append-Block "-- [RUSH MODULE: $modName]`n"
    Append-Block "__MODULES[`"$escapedKey`"] = function(...)`n"
    $startLine = $currentLine
    Append-Block $srcText
    if (-not $srcText.EndsWith("`n")) {
        Append-Block "`n"
    }
    $endLine = $currentLine - 1
    Append-Block "end`n"

    $alias = $null
    if ($modName -match '^(.+)/init$') {
        $alias = $Matches[1]
        $escapedAlias = $alias.Replace("\", "\\").Replace('"', '\"')
        Append-Block "__ALIASES[`"$escapedAlias`"] = `"$escapedKey`"`n"
    }
    Append-Block "`n"

    $moduleMap.Add([PSCustomObject]@{
        Module    = $modName
        Alias     = $alias
        StartLine = $startLine
        EndLine   = $endLine
        Bytes     = [System.Text.Encoding]::UTF8.GetByteCount($srcText)
    })
}

# Append main entry point wrapped cleanly inside a do ... end block
Append-Block "-- [RUSH ENTRY: main]`n"
Append-Block "do`n"
$mainStartLine = $currentLine
Append-Block $mainSource
if (-not $mainSource.EndsWith("`n")) {
    Append-Block "`n"
}
$mainEndLine = $currentLine - 1
Append-Block "end`n"

$bundleText = $sb.ToString()

# Final full-bundle syntax & block balance validation
$bundleRes = [RushLuauValidator]::Validate($bundleText, "dist/rush_hub.luau")
if (-not $bundleRes.IsValid) {
    Write-Host "[Rush Build] Final bundle validation FAILED:" -ForegroundColor Red
    foreach ($err in $bundleRes.Errors) {
        Write-Host "  - $err" -ForegroundColor Red
    }
    exit 1
}

$outDir = Split-Path -Parent $OutputFile
if (-not (Test-Path -LiteralPath $outDir -PathType Container)) {
    [void](New-Item -ItemType Directory -Path $outDir -Force)
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($OutputFile, $bundleText, $utf8NoBom)

$byteSize = [System.Text.Encoding]::UTF8.GetByteCount($bundleText)
$kbSize = [Math]::Round($byteSize / 1024.0, 2)
$totalLines = $currentLine - 1

Write-Host "[Rush Build] Bundle created successfully!" -ForegroundColor Green
Write-Host "  Output : $OutputFile"
Write-Host "  Size   : $byteSize bytes ($kbSize KB) | $totalLines lines"
Write-Host "  Modules: $($moduleFiles.Count)"
foreach ($entry in $moduleMap) {
    $aliasInfo = if ($entry.Alias) { " (alias: $($entry.Alias))" } else { "" }
    Write-Host ("    - {0,-26} L{1}-L{2} ({3} B){4}" -f $entry.Module, $entry.StartLine, $entry.EndLine, $entry.Bytes, $aliasInfo)
}
Write-Host ("    - {0,-26} L{1}-L{2} ({3} B)" -f "main (entry)", $mainStartLine, $mainEndLine, [System.Text.Encoding]::UTF8.GetByteCount($mainSource))
