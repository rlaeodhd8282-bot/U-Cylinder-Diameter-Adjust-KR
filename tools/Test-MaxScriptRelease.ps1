[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$strictUtf8 = New-Object System.Text.UTF8Encoding($false, $true)
$errors = New-Object System.Collections.Generic.List[string]

function Add-ValidationError
{
    param(
        [string]$RelativePath,
        [string]$Message
    )

    $errors.Add("${RelativePath}: ${Message}")
}

function Get-RelativePath
{
    param([string]$FullName)

    $root = $repoRoot.TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    if ($FullName.StartsWith($root, [StringComparison]::OrdinalIgnoreCase))
    {
        return $FullName.Substring($root.Length).Replace([IO.Path]::DirectorySeparatorChar, '/')
    }

    return $FullName
}

function Test-MaxScriptDelimiters
{
    param(
        [string]$RelativePath,
        [string]$Content
    )

    $stack = New-Object System.Collections.Stack
    $state = 'Normal'
    $line = 1
    $index = 0
    $pairs = @{ ')' = '('; ']' = '['; '}' = '{' }

    while ($index -lt $Content.Length)
    {
        $character = $Content[$index]
        $next = if (($index + 1) -lt $Content.Length) { $Content[$index + 1] } else { [char]0 }

        if ($character -eq "`n")
        {
            $line++
        }

        switch ($state)
        {
            'LineComment'
            {
                if ($character -eq "`n") { $state = 'Normal' }
            }
            'BlockComment'
            {
                if (($character -eq '*') -and ($next -eq '/'))
                {
                    $state = 'Normal'
                    $index++
                }
            }
            'String'
            {
                if ($character -eq '\\')
                {
                    $index++
                }
                elseif ($character -eq '"')
                {
                    $state = 'Normal'
                }
            }
            default
            {
                if (($character -eq '-') -and ($next -eq '-'))
                {
                    $state = 'LineComment'
                    $index++
                }
                elseif (($character -eq '/') -and ($next -eq '*'))
                {
                    $state = 'BlockComment'
                    $index++
                }
                elseif ($character -eq '"')
                {
                    $state = 'String'
                }
                elseif ('([{'.Contains([string]$character))
                {
                    $stack.Push([pscustomobject]@{ Character = $character; Line = $line })
                }
                elseif (')]}'.Contains([string]$character))
                {
                    if ($stack.Count -eq 0)
                    {
                        Add-ValidationError $RelativePath "line $line has an unmatched '$character'."
                    }
                    else
                    {
                        $opening = $stack.Pop()
                        if ($opening.Character -ne $pairs[[string]$character])
                        {
                            Add-ValidationError $RelativePath "line $line closes '$character' but line $($opening.Line) opened '$($opening.Character)'."
                        }
                    }
                }
            }
        }

        $index++
    }

    if ($state -eq 'String')
    {
        Add-ValidationError $RelativePath 'contains an unterminated string.'
    }
    elseif ($state -eq 'BlockComment')
    {
        Add-ValidationError $RelativePath 'contains an unterminated block comment.'
    }

    while ($stack.Count -gt 0)
    {
        $opening = $stack.Pop()
        Add-ValidationError $RelativePath "line $($opening.Line) has an unclosed '$($opening.Character)'."
    }
}

$textExtensions = @('.ms', '.mcr', '.md', '.ps1', '.yml', '.yaml', '.json', '.txt')
$textFiles = Get-ChildItem -LiteralPath $repoRoot -Recurse -File | Where-Object {
    $_.FullName -notmatch '[\\/]\.git[\\/]' -and $textExtensions -contains $_.Extension.ToLowerInvariant()
}

if ($textFiles.Count -eq 0)
{
    Add-ValidationError '.' 'no text release files were found.'
}

$contents = @{}
foreach ($file in $textFiles)
{
    $relativePath = Get-RelativePath $file.FullName
    try
    {
        $content = [IO.File]::ReadAllText($file.FullName, $strictUtf8)
        $contents[$file.FullName] = $content
    }
    catch
    {
        Add-ValidationError $relativePath 'is not valid UTF-8.'
        continue
    }

    if ($content.IndexOf([char]0xFFFD) -ge 0)
    {
        Add-ValidationError $relativePath 'contains a Unicode replacement character.'
    }

    if ($content.IndexOf([char]0) -ge 0)
    {
        Add-ValidationError $relativePath 'contains a NUL character.'
    }
}

$drivePathPattern = '(?im)(?<![A-Za-z0-9_])[A-Za-z]' + ':[\\/]'
$internalAddressPattern = '(?i)(local' + 'host|127\.0\.0\.1|10\.\d{1,3}\.\d{1,3}\.\d{1,3}|192\.168\.\d{1,3}\.\d{1,3}|172\.(1[6-9]|2\d|3[0-1])\.\d{1,3}\.\d{1,3})'
$internalMarkers = @(
    ('Fish' + 'Rich'),
    ('Lee' + 'daul')
)
$secretPatterns = @(
    '-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----',
    'AKIA[0-9A-Z]{16}',
    'gh[pousr]_[A-Za-z0-9]{30,}',
    '(?i)(api[_-]?key|secret|token|password)\s*[:=]\s*["''][^"'']{8,}["'']'
)

foreach ($entry in $contents.GetEnumerator())
{
    $relativePath = Get-RelativePath $entry.Key
    $content = $entry.Value

    if ($content -match $drivePathPattern)
    {
        Add-ValidationError $relativePath 'contains an absolute local drive path.'
    }

    if ($content -match $internalAddressPattern)
    {
        Add-ValidationError $relativePath 'contains a local or private network address.'
    }

    foreach ($marker in $internalMarkers)
    {
        if ($content.IndexOf($marker, [StringComparison]::OrdinalIgnoreCase) -ge 0)
        {
            Add-ValidationError $relativePath "contains the internal marker '$marker'."
        }
    }

    foreach ($pattern in $secretPatterns)
    {
        if ($content -match $pattern)
        {
            Add-ValidationError $relativePath 'contains text resembling a credential or private key.'
        }
    }
}

$maxScriptFiles = $textFiles | Where-Object { $_.Extension -in @('.ms', '.mcr') }
if ($maxScriptFiles.Count -eq 0)
{
    Add-ValidationError 'src' 'no MaxScript source file was found.'
}

$dangerousApiNames = @(
    ('shell' + 'Launch'),
    ('DOS' + 'Command'),
    ('Hidden' + 'DOSCommand'),
    ('delete' + 'File'),
    ('save' + 'MaxFile'),
    ('load' + 'MaxFile'),
    ('merge' + 'MAXFile'),
    ('save' + 'Nodes'),
    ('create' + 'File'),
    ('open' + 'File'),
    ('set' + 'INISetting'),
    ('get' + 'INISetting')
)

foreach ($file in $maxScriptFiles)
{
    if (-not $contents.ContainsKey($file.FullName)) { continue }

    $relativePath = Get-RelativePath $file.FullName
    $content = $contents[$file.FullName]
    Test-MaxScriptDelimiters $relativePath $content

    foreach ($apiName in $dangerousApiNames)
    {
        if ($content -match ("(?i)\b" + [regex]::Escape($apiName) + "\b"))
        {
            Add-ValidationError $relativePath "uses review-required API '$apiName'."
        }
    }

    if ($content -match '(?im)^\s*--\s*HOTFIX:')
    {
        Add-ValidationError $relativePath 'contains an old HOTFIX marker.'
    }

    $headerVersion = [regex]::Match($content, '(?im)^\s*Version:\s*([0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?)')
    $constantVersion = [regex]::Match($content, '(?im)^\s*global\s+[A-Za-z0-9_]*VERSION\s*=\s*"([^"]+)"')

    if (-not $headerVersion.Success)
    {
        Add-ValidationError $relativePath 'does not declare a Version header.'
    }

    if ($headerVersion.Success -and $constantVersion.Success -and ($headerVersion.Groups[1].Value -ne $constantVersion.Groups[1].Value))
    {
        Add-ValidationError $relativePath 'has mismatched header and constant versions.'
    }

    if ($content -notmatch '(?im)^\s*Target:\s*Autodesk 3ds Max\s+2023\s*$')
    {
        Add-ValidationError $relativePath 'does not declare Target: Autodesk 3ds Max 2023.'
    }
}

if ($errors.Count -gt 0)
{
    Write-Host "MaxScript release validation failed with $($errors.Count) error(s):" -ForegroundColor Red
    foreach ($validationError in $errors)
    {
        Write-Host " - $validationError" -ForegroundColor Red
    }
    exit 1
}

Write-Host 'MaxScript release validation passed.' -ForegroundColor Green
Write-Host "Checked $($textFiles.Count) text file(s) and $($maxScriptFiles.Count) MaxScript file(s)."
