<#
.SYNOPSIS

PSApppDeployToolkit - This script performs the installation or uninstallation of an application(s).

.DESCRIPTION

- The script is provided as a template to perform an install or uninstall of an application(s).
- The script either performs an "Install" deployment type or an "Uninstall" deployment type.
- The install deployment type is broken down into 3 main sections/phases: Pre-Install, Install, and Post-Install.

The script dot-sources the AppDeployToolkitMain.ps1 script which contains the logic and functions required to install or uninstall an application.

PSApppDeployToolkit is licensed under the GNU LGPLv3 License - (C) 2023 PSAppDeployToolkit Team (Sean Lillis, Dan Cunningham and Muhammad Mashwani).

This program is free software: you can redistribute it and/or modify it under the terms of the GNU Lesser General Public License as published by the
Free Software Foundation, either version 3 of the License, or any later version. This program is distributed in the hope that it will be useful, but
WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License
for more details. You should have received a copy of the GNU Lesser General Public License along with this program. If not, see <http://www.gnu.org/licenses/>.

.PARAMETER DeploymentType

The type of deployment to perform. Default is: Install.

.PARAMETER DeployMode

Specifies whether the installation should be run in Interactive, Silent, or NonInteractive mode. Default is: Interactive. Options: Interactive = Shows dialogs, Silent = No dialogs, NonInteractive = Very silent, i.e. no blocking apps. NonInteractive mode is automatically set if it is detected that the process is not user interactive.

.PARAMETER AllowRebootPassThru

Allows the 3010 return code (requires restart) to be passed back to the parent process (e.g. SCCM) if detected from an installation. If 3010 is passed back to SCCM, a reboot prompt will be triggered.

.PARAMETER TerminalServerMode

Changes to "user install mode" and back to "user execute mode" for installing/uninstalling applications for Remote Desktop Session Hosts/Citrix servers.

.PARAMETER DisableLogging

Disables logging to file for the script. Default is: $false.

.EXAMPLE

powershell.exe -Command "& { & '.\Deploy-Application.ps1' -DeployMode 'Silent'; Exit $LastExitCode }"

.EXAMPLE

powershell.exe -Command "& { & '.\Deploy-Application.ps1' -AllowRebootPassThru; Exit $LastExitCode }"

.EXAMPLE

powershell.exe -Command "& { & '.\Deploy-Application.ps1' -DeploymentType 'Uninstall'; Exit $LastExitCode }"

.EXAMPLE

Deploy-Application.exe -DeploymentType "Install" -DeployMode "Silent"

.INPUTS

None

You cannot pipe objects to this script.

.OUTPUTS

None

This script does not generate any output.

.NOTES

Toolkit Exit Code Ranges:
- 60000 - 68999: Reserved for built-in exit codes in Deploy-Application.ps1, Deploy-Application.exe, and AppDeployToolkitMain.ps1
- 69000 - 69999: Recommended for user customized exit codes in Deploy-Application.ps1
- 70000 - 79999: Recommended for user customized exit codes in AppDeployToolkitExtensions.ps1

.LINK

https://psappdeploytoolkit.com
#>


[CmdletBinding()]
Param (
    [Parameter(Mandatory = $false)]
    [ValidateSet('Install', 'Uninstall', 'Repair')]
    [String]$DeploymentType = 'Install',
    [Parameter(Mandatory = $false)]
    [ValidateSet('Interactive', 'Silent', 'NonInteractive')]
    [String]$DeployMode = 'Interactive',
    [Parameter(Mandatory = $false)]
    [switch]$AllowRebootPassThru = $false,
    [Parameter(Mandatory = $false)]
    [switch]$TerminalServerMode = $false,
    [Parameter(Mandatory = $false)]
    [switch]$DisableLogging = $false
)

Try {
    ## Set the script execution policy for this process
    Try {
        Set-ExecutionPolicy -ExecutionPolicy 'ByPass' -Scope 'Process' -Force -ErrorAction 'Stop'
    }
    Catch {
    }

    ##*===============================================
    ##* VARIABLE DECLARATION
    ##*===============================================
    ## Variables: Application
    [String]$appVendor = 'Adobe'
    [String]$appName = 'Adobe Acrobat DC (64-bit)'
    [String]$appVersion = '21.001.20135'
    [String]$appArch = 'x64'
    [String]$appLang = 'EN'
    [String]$appRevision = '01'
    [String]$appScriptVersion = '1.0.6'
    [String]$appScriptDate = '24/11/2026'
    [String]$appScriptAuthor = 'Packaging Factory'
    ##*===============================================
    ## Variables: Install Titles (Only set here to override defaults set by the toolkit)
    [String]$installName = ''
    [String]$installTitle = ''

    ##* Do not modify section below
    #region DoNotModify

    ## Variables: Exit Code
    [Int32]$mainExitCode = 0

    ## Variables: Script
    [String]$deployAppScriptFriendlyName = 'Deploy Application'
    [Version]$deployAppScriptVersion = [Version]'3.9.3'
    [String]$deployAppScriptDate = '02/05/2023'
    [Hashtable]$deployAppScriptParameters = $PsBoundParameters

    ## Variables: Environment
    If (Test-Path -LiteralPath 'variable:HostInvocation') {
        $InvocationInfo = $HostInvocation
    }
    Else {
        $InvocationInfo = $MyInvocation
    }
    [String]$scriptDirectory = Split-Path -Path $InvocationInfo.MyCommand.Definition -Parent

    ## Dot source the required App Deploy Toolkit Functions
    Try {
        [String]$moduleAppDeployToolkitMain = "$scriptDirectory\AppDeployToolkit\AppDeployToolkitMain.ps1"
        If (-not (Test-Path -LiteralPath $moduleAppDeployToolkitMain -PathType 'Leaf')) {
            Throw "Module does not exist at the specified location [$moduleAppDeployToolkitMain]."
        }
        If ($DisableLogging) {
            . $moduleAppDeployToolkitMain -DisableLogging
        }
        Else {
            . $moduleAppDeployToolkitMain
        }
    }
    Catch {
        If ($mainExitCode -eq 0) {
            [Int32]$mainExitCode = 60008
        }
        Write-Error -Message "Module [$moduleAppDeployToolkitMain] failed to load: `n$($_.Exception.Message)`n `n$($_.InvocationInfo.PositionMessage)" -ErrorAction 'Continue'
        ## Exit the script, returning the exit code to SCCM
        If (Test-Path -LiteralPath 'variable:HostInvocation') {
            $script:ExitCode = $mainExitCode; Exit
        }
        Else {
            Exit $mainExitCode
        }
    }

    #endregion
    ##* Do not modify section above
    ##*===============================================
    ##* END VARIABLE DECLARATION
    ##*===============================================

    If ($deploymentType -ine 'Uninstall' -and $deploymentType -ine 'Repair') {
        ##*===============================================
        ##* PRE-INSTALLATION
        ##*===============================================
        [String]$installPhase = 'Pre-Installation'

        ## Show Welcome Message, close Internet Explorer if required, allow up to 3 deferrals, verify there is enough disk space to complete the install, and persist the prompt
        Show-InstallationWelcome -CloseApps 'iexplore,Acrobat,AcroRd32' -AllowDefer -DeferTimes 3 -CheckDiskSpace -PersistPrompt

        ## Show Progress Message (with the default message)
        Show-InstallationProgress

        ## <Perform Pre-Installation tasks here>

        # Desinstallation de tous les Acrobat MSI machine, sans comparaison de version.
        $ApplicationLogDirectory = 'C:\_Logs_application'
        New-Item -Path $ApplicationLogDirectory -ItemType Directory -Force -ErrorAction Stop | Out-Null
        $GuidPattern = '^\{[0-9A-Fa-f]{8}-(?:[0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}\}$'
        $NamePattern = '^Adobe Acrobat(?:\s+(?:DC|Pro|Standard|Professional|X|XI|\d{1,4}))*\s*(?:\((?:32|64)[ -]bits?\))?$'
        $TargetCode = '{AC76BA86-1033-FFFF-7760-BC15014EA700}'
        $ProblemCode = '{AC76BA86-1036-1033-7760-BC15014EA700}'
        $KnownCodes = @($ProblemCode, $TargetCode)
        $ReaderCode = '{AC76BA86-7AD7-1036-7B44-AC0F074E4100}'
        $ReaderRegistry = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\UserData\S-1-5-18\Products\68AB67CA7DA76301B744CAF070E41400\InstallProperties'
        function Get-TargetReader {
            foreach ($View in @('Registry64','Registry32')) {
                $Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', $View)
                try {
                    $Entry = $Base.OpenSubKey($ReaderRegistry)
                    if (-not $Entry) { continue }
                    try {
                        $Name = [string]$Entry.GetValue('DisplayName')
                        $Version = [string]$Entry.GetValue('DisplayVersion')
                        Write-Log -Message "Reader : $Name ; version $Version ; GUID $ReaderCode ; vue $View"
                        if ($Name -match '^Adobe Acrobat Reader(?:\s|$)') { return $true }
                    } finally { $Entry.Dispose() }
                } finally { $Base.Dispose() }
            }
            return $false
        }
        $TattooPath = 'HKLM:\SOFTWARE\OFII\Adobe Acrobat DC (64-bit)'
        foreach ($RequiredFile in @((Join-Path $dirFiles 'AcroPro.msi'), (Join-Path $dirFiles 'AcroPro.mst'))) {
            if (-not (Test-Path -LiteralPath $RequiredFile -PathType Leaf)) { throw "Fichier absent : $RequiredFile" }
        }
        $WindowsInstaller = New-Object -ComObject WindowsInstaller.Installer
        function Get-AcrobatMsiState([string]$ProductCode) {
            [int]$WindowsInstaller.GetType().InvokeMember('ProductState', 'GetProperty', $null, $WindowsInstaller, @($ProductCode))
        }
        function Get-AcrobatCandidates {
            $Found = @{}
            foreach ($View in @('Registry64','Registry32')) {
                $Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', $View)
                try {
                    $Root = $Base.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')
                    if ($Root) {
                        try {
                            foreach ($Id in $Root.GetSubKeyNames()) {
                                $Entry = $Root.OpenSubKey($Id)
                                if (-not $Entry) { continue }
                                try {
                                    $Name = [string]$Entry.GetValue('DisplayName')
                                    if ($Name -notmatch $NamePattern) { continue }
                                    if ($Id -notmatch $GuidPattern) { throw "Acrobat non MSI ou GUID inconnu : $Name ($Id)" }
                                    $Found[$Id] = $Name
                                } finally { $Entry.Dispose() }
                            }
                        } finally { $Root.Dispose() }
                    }
                    # Inventaire MSI machine independant de la lecture COM du nom.
                    $MsiRoot = $Base.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\UserData\S-1-5-18\Products')
                    if ($MsiRoot) {
                        try {
                            foreach ($Packed in $MsiRoot.GetSubKeyNames()) {
                                if ($Packed -notmatch '^[0-9A-Fa-f]{32}$') { continue }
                                $Props = $MsiRoot.OpenSubKey("$Packed\InstallProperties")
                                if (-not $Props) { continue }
                                try {
                                    $Name = [string]$Props.GetValue('DisplayName')
                                    if ($Name -notmatch $NamePattern) { continue }
                                    $Parts = @()
                                    foreach ($Segment in @($Packed.Substring(0,8), $Packed.Substring(8,4), $Packed.Substring(12,4))) {
                                        $Chars = $Segment.ToCharArray()
                                        [array]::Reverse($Chars)
                                        $Parts += (-join $Chars)
                                    }
                                    $Tail = ''
                                    for ($i = 16; $i -lt 32; $i += 2) {
                                        $Tail += [string]$Packed[$i+1] + [string]$Packed[$i]
                                    }
                                    $Id = ('{{{0}-{1}-{2}-{3}-{4}}}' -f $Parts[0], $Parts[1], $Parts[2], $Tail.Substring(0,4), $Tail.Substring(4)).ToUpperInvariant()
                                    $Found[$Id] = $Name
                                } finally { $Props.Dispose() }
                            }
                        } finally { $MsiRoot.Dispose() }
                    }
                    $Adobe = $Base.OpenSubKey('SOFTWARE\Adobe\Adobe Acrobat\DC\Installer')
                    if ($Adobe) {
                        try {
                            $Id = [string]$Adobe.GetValue('ProductCode')
                            if ($Id -match $GuidPattern) {
                                if ((Get-AcrobatMsiState $Id) -eq 5) {
                                    $Found[$Id] = 'Adobe Acrobat (registre Adobe)'
                                }
                            }
                        } finally { $Adobe.Dispose() }
                    }
                } finally { $Base.Dispose() }
            }
            # MSI machine, y compris les produits masques dans Uninstall.
            try {
            foreach ($Product in $WindowsInstaller.ProductsEx('', '', 4)) {
                $Id = [string]$Product.ProductCode
                if ($Id -notmatch $GuidPattern) { continue }
                if ($Id -in $KnownCodes) { $Found[$Id] = 'Adobe Acrobat (MSI machine connu)'; continue }
                try {
                    $Name = [string]$Product.GetType().InvokeMember('InstallProperty','GetProperty',$null,$Product,@('InstalledProductName'))
                    if ($Name -match '\bReader\b') { $Found.Remove($Id); continue }
                    if ($Name -match $NamePattern) { $Found[$Id] = $Name }
                } catch { Write-Log -Message "Nom MSI inaccessible : $Id" -Severity 2 }
            }
            } catch { Write-Log -Message "Enumeration MSI COM incomplete : $($_.Exception.Message)" -Severity 2 }
            # GUID connus : controle MSI et enregistrement machine, meme si masque.
            foreach ($KnownCode in $KnownCodes) {
                $State = Get-AcrobatMsiState $KnownCode
                Write-Log -Message "Verification GUID connu : $KnownCode ; etat MSI = $State"
                if ($State -eq 5) { $Found[$KnownCode] = 'Adobe Acrobat (GUID connu)' }
            }
            # Reader cible par GUID, sans restriction de version ; autres Reader exclus.
            [void]$Found.Remove($ReaderCode)
            if (Get-TargetReader) { $Found[$ReaderCode] = 'Adobe Acrobat Reader (GUID cible, toutes versions)' }
            return $Found
        }
        $RebootRequired = $false
        # Validate installation media before removing the existing product.
        foreach ($RequiredFile in @((Join-Path $dirFiles 'AcroPro.msi'), (Join-Path $dirFiles 'AcroPro.mst'))) {
            if (-not (Test-Path -LiteralPath $RequiredFile -PathType Leaf)) { throw "Fichier requis absent : [$RequiredFile]" }
        }
        $Candidates = Get-AcrobatCandidates
        if (Test-Path -LiteralPath $TattooPath) { Remove-Item -LiteralPath $TattooPath -Recurse -Force -ErrorAction Stop }
        # Tentative explicite du GUID problematique, meme si la detection MSI est incomplete.
        # 1605 / 1614 sont acceptes si le produit est effectivement absent.
        $Candidates[$ProblemCode] = 'Adobe Acrobat (GUID prioritaire)'
        $RemovalOrder = @()
        if ($Candidates.ContainsKey($ReaderCode)) { $RemovalOrder += $ReaderCode }
        $RemovalOrder += $ProblemCode
        $RemovalOrder += @($Candidates.Keys | Where-Object { $_ -notin @($ProblemCode, $ReaderCode) })
        Write-Log -Message "Ordre de desinstallation : $($RemovalOrder -join ', ')"
        foreach ($Code in $RemovalOrder) {
            if ($Code -eq $ReaderCode -and -not (Get-TargetReader)) {
                Write-Log -Message 'Reader cible absent ou nom non reconnu : conservation.'
                continue
            }
            $Log = Join-Path $ApplicationLogDirectory "Acrobat_PreUninstall_$Code.log"
            $RemovalParameters = '/x "{0}" /qn /norestart /L*v "{1}"' -f $Code, $Log
            Write-Log -Message "Desinstallation $($Candidates[$Code]) : msiexec.exe $RemovalParameters"
            $Result = Execute-Process -Path "$env:SystemRoot\System32\msiexec.exe" -Parameters $RemovalParameters -WindowStyle Hidden -PassThru -ContinueOnError $true
            if ($null -eq $Result -or $null -eq $Result.ExitCode) { throw "Code retour absent : $Code" }
            Write-Log -Message "Code retour desinstallation $Code : $($Result.ExitCode)"
            if ($Result.ExitCode -eq 1641) { throw 'Redemarrage deja initie par Windows Installer : installation interrompue.' }
            if ($Result.ExitCode -eq 3010) {
                $RebootRequired = $true
                Write-Log -Message 'Desinstallation reussie (3010). Poursuite sans redemarrage intermediaire.' -Severity 2
            }
            if ($Result.ExitCode -notin @(0,1605,1614,3010)) { throw "Echec desinstallation ${Code} : $($Result.ExitCode)" }
            if ((Get-AcrobatMsiState $Code) -eq 5) { throw "Acrobat toujours installe : $Code" }
        }
        $Remaining = Get-AcrobatCandidates
        if ($Remaining.Count -gt 0) { throw "Acrobat encore detecte : $($Remaining.Keys -join ', ')" }

        ##*===============================================
        ##* INSTALLATION
        ##*===============================================
        [String]$installPhase = 'Installation'

        ## <Perform Installation tasks here>

        # ==============================================================
        # INSTALLATION MSI SILENCIEUSE
        # ==============================================================

        $ApplicationLogDirectory = 'C:\_Logs_application'

        if (-not (Test-Path -LiteralPath $ApplicationLogDirectory)) {
            New-Item -Path $ApplicationLogDirectory -ItemType Directory -Force | Out-Null
        }

        $InstallLog = Join-Path $ApplicationLogDirectory 'Adobe Acrobat DC (64-bit)_Install.log'

        $MsiPath = Join-Path $dirFiles 'AcroPro.msi'

        $MstPath = Join-Path $dirFiles 'AcroPro.mst'
        foreach ($RequiredFile in @($MsiPath, $MstPath)) {
            if (-not (Test-Path -LiteralPath $RequiredFile -PathType Leaf)) { throw "Fichier requis absent : [$RequiredFile]" }
        }
        $MsiInstallParameters = "/i `"$MsiPath`" TRANSFORMS=`"$MstPath`" /qn /norestart /L*v `"$InstallLog`""

        Write-Log -Message "msiexec.exe $MsiInstallParameters"
        $InstallResult = Execute-Process -Path "$env:SystemRoot\System32\msiexec.exe" -Parameters $MsiInstallParameters -WindowStyle Hidden -PassThru -ContinueOnError $true
        if ($null -eq $InstallResult -or $null -eq $InstallResult.ExitCode) { throw 'Code retour installation absent.' }
        if ($InstallResult.ExitCode -notin @(0,3010)) { throw "Echec installation : $($InstallResult.ExitCode)" }
        if ($InstallResult.ExitCode -eq 3010) { $RebootRequired = $true }



        ##*===============================================
        ##* POST-INSTALLATION
        ##*===============================================
        [String]$installPhase = 'Post-Installation'

        ## <Perform Post-Installation tasks here>

        # ==============================================================
        # TATOUAGE APPLICATION
        # ==============================================================

        # Verification de la version reelle avant tatouage.
        $Exe = Join-Path $env:ProgramW6432 'Adobe\Acrobat DC\Acrobat\Acrobat.exe'
        if (-not (Test-Path -LiteralPath $Exe -PathType Leaf)) { throw "Executable Acrobat absent : $Exe" }
        $Info = (Get-Item -LiteralPath $Exe -ErrorAction Stop).VersionInfo
        $ActualVersion = [version]::new($Info.FileMajorPart, $Info.FileMinorPart, $Info.FileBuildPart)
        if ($ActualVersion -ne [version]$appVersion) { throw "Version Acrobat incorrecte : $ActualVersion (cible $appVersion)" }
        Write-Log -Message "Version Acrobat verifiee : $ActualVersion"

        $TattooPath = 'HKLM:\SOFTWARE\OFII\Adobe Acrobat DC (64-bit)'

        if (-not (Test-Path -LiteralPath $TattooPath)) {
            New-Item -Path $TattooPath -Force | Out-Null
        }

        New-ItemProperty -Path $TattooPath -Name 'Application'   -Value 'Adobe Acrobat DC (64-bit)'   -PropertyType String -Force | Out-Null
        New-ItemProperty -Path $TattooPath -Name 'Version'       -Value $appVersion       -PropertyType String -Force | Out-Null
        New-ItemProperty -Path $TattooPath -Name 'Vendor'        -Value 'Adobe'        -PropertyType String -Force | Out-Null
        New-ItemProperty -Path $TattooPath -Name 'Architecture'  -Value 'x64'  -PropertyType String -Force | Out-Null
        New-ItemProperty -Path $TattooPath -Name 'InstallerType' -Value 'MSI' -PropertyType String -Force | Out-Null
        New-ItemProperty -Path $TattooPath -Name 'ProductCode'   -Value '{AC76BA86-1033-FFFF-7760-BC15014EA700}'   -PropertyType String -Force | Out-Null
        New-ItemProperty -Path $TattooPath -Name 'InstallDate'   -Value (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') -PropertyType String -Force | Out-Null


        if ($RebootRequired) {
            $mainExitCode = 3010
            Write-Log -Message 'Installation et controle termines. Redemarrage final requis (3010).'
        }

        ## Display a message at the end of the install
        ## If (-not $useDefaultMsi) {
        ##    Show-InstallationPrompt -Message 'You can customize text to appear at the end of an install or remove it completely for unattended installations.' -ButtonRightText 'OK' -Icon Information -NoWait
        ## }
    }
    ElseIf ($deploymentType -ieq 'Uninstall') {
        ##*===============================================
        ##* PRE-UNINSTALLATION
        ##*===============================================
        [String]$installPhase = 'Pre-Uninstallation'

        ## Show Welcome Message, close Internet Explorer with a 60 second countdown before automatically closing
        Show-InstallationWelcome -CloseApps 'iexplore' -CloseAppsCountdown 60

        ## Show Progress Message (with the default message)
        Show-InstallationProgress

        ## <Perform Pre-Uninstallation tasks here>


        ##*===============================================
        ##* UNINSTALLATION
        ##*===============================================
        [String]$installPhase = 'Uninstallation'

        ## <Perform Uninstallation tasks here>

        # ==============================================================
        # DESINSTALLATION MSI SILENCIEUSE
        # ==============================================================

        $ApplicationLogDirectory = 'C:\_Logs_application'

        if (-not (Test-Path -LiteralPath $ApplicationLogDirectory)) {
            New-Item -Path $ApplicationLogDirectory -ItemType Directory -Force | Out-Null
        }

        $UninstallLog = Join-Path $ApplicationLogDirectory 'Adobe Acrobat DC (64-bit)_Uninstall.log'

        $MsiPath = Join-Path $dirFiles 'AcroPro.msi'

        if (-not (Test-Path -LiteralPath $MsiPath -PathType Leaf)) { throw "MSI absent : [$MsiPath]" }
        $MsiUninstallParameters = "/x `"$MsiPath`" /qn /norestart /L*v `"$UninstallLog`""

        Write-Log -Message "msiexec.exe $MsiUninstallParameters"
        Execute-Process -Path "$env:SystemRoot\System32\msiexec.exe" -Parameters $MsiUninstallParameters -WindowStyle Hidden



        ##*===============================================
        ##* POST-UNINSTALLATION
        ##*===============================================
        [String]$installPhase = 'Post-Uninstallation'

        ## <Perform Post-Uninstallation tasks here>

        # ==============================================================
        # SUPPRESSION DU TATOUAGE APPLICATION
        # ==============================================================

        $TattooPath = 'HKLM:\SOFTWARE\OFII\Adobe Acrobat DC (64-bit)'

        if (Test-Path -LiteralPath $TattooPath) {
            Remove-Item -LiteralPath $TattooPath -Recurse -Force -ErrorAction SilentlyContinue
        }



    }
    ElseIf ($deploymentType -ieq 'Repair') {
        ##*===============================================
        ##* PRE-REPAIR
        ##*===============================================
        [String]$installPhase = 'Pre-Repair'

        ## Show Welcome Message, close Internet Explorer with a 60 second countdown before automatically closing
        Show-InstallationWelcome -CloseApps 'iexplore' -CloseAppsCountdown 60

        ## Show Progress Message (with the default message)
        Show-InstallationProgress

        ## <Perform Pre-Repair tasks here>

        ##*===============================================
        ##* REPAIR
        ##*===============================================
        [String]$installPhase = 'Repair'

        ## Handle Zero-Config MSI Repairs
        If ($useDefaultMsi) {
            [Hashtable]$ExecuteDefaultMSISplat = @{ Action = 'Repair'; Path = $defaultMsiFile; }; If ($defaultMstFile) {
                $ExecuteDefaultMSISplat.Add('Transform', $defaultMstFile)
            }
            Execute-MSI @ExecuteDefaultMSISplat
        }
        ## <Perform Repair tasks here>

        ##*===============================================
        ##* POST-REPAIR
        ##*===============================================
        [String]$installPhase = 'Post-Repair'

        ## <Perform Post-Repair tasks here>


    }
    ##*===============================================
    ##* END SCRIPT BODY
    ##*===============================================

    ## Call the Exit-Script function to perform final cleanup operations
    Exit-Script -ExitCode $mainExitCode
}
Catch {
    [Int32]$mainExitCode = 60001
    [String]$mainErrorMessage = "$(Resolve-Error)"
    Write-Log -Message $mainErrorMessage -Severity 3 -Source $deployAppScriptFriendlyName
    Show-DialogBox -Text $mainErrorMessage -Icon 'Stop'
    Exit-Script -ExitCode $mainExitCode
}

