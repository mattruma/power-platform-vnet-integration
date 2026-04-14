<#
.SYNOPSIS
    Sets up Virtual Network Integration for Power Platform environments.

.DESCRIPTION
    This script automates the setup of VNET integration for Power Platform as outlined in:
    https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure

    The script performs the following steps:
    1. Authenticates to Azure and Power Platform
    2. Creates or validates Azure resources (Resource Group, VNet, Subnet)
    3. Delegates subnets to Power Platform
    4. Creates enterprise policy
    5. Links the policy to the specified Power Platform environment

.PARAMETER SubscriptionId
    The Azure subscription ID where resources will be created.

.PARAMETER ResourceGroupName
    The name of the Azure resource group (will be created if it doesn't exist).

.PARAMETER Location
    The Azure location for resources (e.g., 'eastus', 'westus').

.PARAMETER VirtualNetworkName
    The name of the virtual network (will be created if it doesn't exist).

.PARAMETER SubnetName
    The name of the subnet to delegate to Power Platform.

.PARAMETER PolicyName
    The name of the enterprise policy to create.

.PARAMETER PolicyLocation
    The Power Platform geography location (e.g., 'unitedstates', 'europe').

.PARAMETER EnvironmentId
    The Power Platform environment ID to link the policy to.

.PARAMETER AddressPrefix
    The address prefix for the VNet (default: '10.0.0.0/16').

.PARAMETER SubnetAddressPrefix
    The address prefix for the subnet (default: '10.0.0.0/24').

.PARAMETER SecondaryRegion
    Optional: Secondary Azure region for dual-region geography setup.

.PARAMETER SecondaryVirtualNetworkName
    Optional: Name of the secondary virtual network for dual-region setup.

.PARAMETER SecondarySubnetName
    Optional: Name of the secondary subnet for dual-region setup.

.PARAMETER SecondaryAddressPrefix
    Optional: Address prefix for the secondary VNet (default: '10.1.0.0/16').

.PARAMETER SecondarySubnetAddressPrefix
    Optional: Address prefix for the secondary subnet (default: '10.1.0.0/24').

.PARAMETER CreateNATGateway
    Switch to create NAT Gateway for public internet access.

.PARAMETER GrantAdminReadAccess
    Switch to grant read access to Power Platform administrators.

.EXAMPLE
    .\Setup-PowerPlatformVNETIntegration.ps1 `
        -SubscriptionId "00000000-0000-0000-0000-000000000000" `
        -ResourceGroupName "myResourceGroup" `
        -Location "eastus" `
        -VirtualNetworkName "myVnet" `
        -SubnetName "mySubnet" `
        -PolicyName "myPolicy" `
        -PolicyLocation "unitedstates" `
        -EnvironmentId "00000000-0000-0000-0000-000000000000"

.EXAMPLE
    # Dual-region setup with NAT Gateway
    .\Setup-PowerPlatformVNETIntegration.ps1 `
        -SubscriptionId "00000000-0000-0000-0000-000000000000" `
        -ResourceGroupName "myResourceGroup" `
        -Location "eastus" `
        -VirtualNetworkName "myVnet-eastus" `
        -SubnetName "mySubnet" `
        -SecondaryRegion "westus" `
        -SecondaryVirtualNetworkName "myVnet-westus" `
        -SecondarySubnetName "mySubnet" `
        -PolicyName "myPolicy" `
        -PolicyLocation "unitedstates" `
        -EnvironmentId "00000000-0000-0000-0000-000000000000" `
        -CreateNATGateway

.NOTES
    Author: PowerShell Script Generator
    Date: April 13, 2026
    Version: 1.0
    
    Prerequisites:
    - PowerShell 5.1 or PowerShell Core 7+
    - Azure PowerShell module (Az)
    - Network Contributor role in Azure
    - Power Platform Administrator role
    - Managed Environment for Power Platform
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory = $true)]
    [string]$SubscriptionId,

    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $true)]
    [string]$Location,

    [Parameter(Mandatory = $true)]
    [string]$VirtualNetworkName,

    [Parameter(Mandatory = $true)]
    [string]$SubnetName,

    [Parameter(Mandatory = $true)]
    [string]$PolicyName,

    [Parameter(Mandatory = $true)]
    [ValidateSet('unitedstates', 'europe', 'asia', 'australia', 'india', 'japan', 'canada', 
                 'southamerica', 'unitedkingdom', 'france', 'germany', 'unitedarabemirates',
                 'switzerland', 'norway', 'southafrica', 'singapore', 'korea')]
    [string]$PolicyLocation,

    [Parameter(Mandatory = $true)]
    [string]$EnvironmentId,

    [Parameter(Mandatory = $false)]
    [string]$AddressPrefix = '10.0.0.0/16',

    [Parameter(Mandatory = $false)]
    [string]$SubnetAddressPrefix = '10.0.0.0/24',

    [Parameter(Mandatory = $false)]
    [string]$SecondaryRegion,

    [Parameter(Mandatory = $false)]
    [string]$SecondaryVirtualNetworkName,

    [Parameter(Mandatory = $false)]
    [string]$SecondarySubnetName,

    [Parameter(Mandatory = $false)]
    [string]$SecondaryAddressPrefix = '10.1.0.0/16',

    [Parameter(Mandatory = $false)]
    [string]$SecondarySubnetAddressPrefix = '10.1.0.0/24',

    [Parameter(Mandatory = $false)]
    [switch]$CreateNATGateway,

    [Parameter(Mandatory = $false)]
    [switch]$GrantAdminReadAccess
)

#Requires -RunAsAdministrator

# Set strict mode and error handling
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

#region Helper Functions

function Write-Log {
    param(
        [string]$Message,
        [ValidateSet('Info', 'Warning', 'Error', 'Success')]
        [string]$Level = 'Info'
    )
    
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $color = switch ($Level) {
        'Info'    { 'Cyan' }
        'Warning' { 'Yellow' }
        'Error'   { 'Red' }
        'Success' { 'Green' }
    }
    
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

function Invoke-AzOperationWithMFA {
    param(
        [Parameter(Mandatory = $true)]
        [scriptblock]$ScriptBlock,
        [Parameter(Mandatory = $false)]
        [int]$MaxRetries = 1
    )
    
    $attempt = 0
    while ($attempt -le $MaxRetries) {
        try {
            return & $ScriptBlock
        }
        catch {
            $errorMessage = $_.Exception.Message
            
            # Check if this is an MFA error
            if ($errorMessage -like "*MFA*" -or 
                $errorMessage -like "*ClaimsChallenge*" -or 
                $errorMessage -like "*authenticated through MFA*") {
                
                if ($attempt -lt $MaxRetries) {
                    Write-Log "MFA authentication required. Attempting to re-authenticate..." -Level Warning
                    
                    # Extract claims challenge from error if available
                    $claimsChallenge = $null
                    if ($errorMessage -match 'ClaimsChallenge "([^"]+)"') {
                        $claimsChallenge = $matches[1]
                    }
                    
                    # Get current tenant
                    $currentContext = Get-AzContext
                    $tenantId = $currentContext.Tenant.Id
                    
                    # Re-authenticate with MFA
                    Write-Log "Opening browser for MFA authentication..." -Level Info
                    try {
                        if ($claimsChallenge) {
                            Connect-AzAccount -Tenant $tenantId -ClaimsChallenge $claimsChallenge -ErrorAction Stop | Out-Null
                        }
                        else {
                            Connect-AzAccount -Tenant $tenantId -ErrorAction Stop | Out-Null
                        }
                        Write-Log "MFA authentication successful. Retrying operation..." -Level Success
                        $attempt++
                        continue
                    }
                    catch {
                        Write-Log "Failed to authenticate: $_" -Level Error
                        throw
                    }
                }
                else {
                    Write-Log "Max retry attempts reached. MFA authentication required." -Level Error
                    throw
                }
            }
            else {
                # Not an MFA error, rethrow
                throw
            }
        }
    }
}

function Test-ModuleInstalled {
    param([string]$ModuleName)
    
    $module = Get-Module -ListAvailable -Name $ModuleName
    return $null -ne $module
}

function Install-RequiredModule {
    param(
        [string]$ModuleName,
        [string]$MinimumVersion = $null
    )
    
    Write-Log "Checking for module: $ModuleName" -Level Info
    
    # Check if module is already imported
    $importedModule = Get-Module -Name $ModuleName
    if ($importedModule) {
        Write-Log "Module $ModuleName is already imported (version: $($importedModule.Version))" -Level Success
        return
    }
    
    if (Test-ModuleInstalled -ModuleName $ModuleName) {
        Write-Log "Module $ModuleName is already installed" -Level Success
        try {
            Import-Module $ModuleName -ErrorAction Stop -WarningAction SilentlyContinue
            Write-Log "Module $ModuleName imported successfully" -Level Success
        }
        catch {
            # Handle assembly loading conflicts (common with Az and PowerPlatform modules)
            if ($_.Exception.Message -like "*Assembly with same name is already loaded*" -or 
                $_.Exception.Message -like "*Could not load file or assembly*") {
                Write-Log "Assembly conflict detected, but module may still be functional" -Level Warning
                
                # Verify the module's cmdlets are available
                $importedModule = Get-Module -Name $ModuleName
                if ($importedModule) {
                    Write-Log "Module $ModuleName is functional despite assembly warning" -Level Success
                }
                else {
                    Write-Log "Attempting to import module with assembly conflict tolerance..." -Level Warning
                    Import-Module $ModuleName -ErrorAction SilentlyContinue -WarningAction SilentlyContinue
                    
                    # Final check
                    $importedModule = Get-Module -Name $ModuleName
                    if ($importedModule) {
                        Write-Log "Module $ModuleName imported successfully (with assembly conflict handled)" -Level Success
                    }
                    else {
                        Write-Log "Failed to import module ${ModuleName}: $_" -Level Error
                        throw
                    }
                }
            }
            else {
                Write-Log "Failed to import module ${ModuleName}: $_" -Level Error
                throw
            }
        }
    }
    else {
        Write-Log "Installing module: $ModuleName" -Level Warning
        try {
            # Ensure we're using TLS 1.2 for PowerShell Gallery
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            
            # Install NuGet provider if not present
            $nugetProvider = Get-PackageProvider -Name NuGet -ErrorAction SilentlyContinue
            if (-not $nugetProvider) {
                Write-Log "Installing NuGet package provider..." -Level Info
                Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser | Out-Null
            }
            
            # Ensure PSGallery is registered and trusted
            $psGallery = Get-PSRepository -Name PSGallery -ErrorAction SilentlyContinue
            if (-not $psGallery) {
                Write-Log "Registering PSGallery repository..." -Level Info
                Register-PSRepository -Default -ErrorAction SilentlyContinue
            }
            
            # Set PSGallery as trusted to avoid prompts
            if ((Get-PSRepository -Name PSGallery).InstallationPolicy -ne 'Trusted') {
                Set-PSRepository -Name PSGallery -InstallationPolicy Trusted
            }
            
            # Install the module
            if ($MinimumVersion) {
                Install-Module -Name $ModuleName -MinimumVersion $MinimumVersion -Scope CurrentUser -Force -AllowClobber
            }
            else {
                Install-Module -Name $ModuleName -Scope CurrentUser -Force -AllowClobber
            }
            
            # Import with assembly conflict handling
            try {
                Import-Module $ModuleName -ErrorAction Stop -WarningAction SilentlyContinue
                Write-Log "Module $ModuleName installed and imported successfully" -Level Success
            }
            catch {
                if ($_.Exception.Message -like "*Assembly with same name is already loaded*" -or 
                    $_.Exception.Message -like "*Could not load file or assembly*") {
                    Import-Module $ModuleName -ErrorAction SilentlyContinue -WarningAction SilentlyContinue
                    $importedModule = Get-Module -Name $ModuleName
                    if ($importedModule) {
                        Write-Log "Module $ModuleName installed successfully (with assembly conflict handled)" -Level Success
                    }
                    else {
                        throw
                    }
                }
                else {
                    throw
                }
            }
        }
        catch {
            Write-Log "Failed to install module ${ModuleName}: $_" -Level Error
            throw
        }
    }
}

#endregion

#region Main Script

try {
    Write-Log "=== Starting Power Platform VNET Integration Setup ===" -Level Info
    
    # Workaround for module variable issues during installation
    if (-not (Test-Path variable:Global:InPesterExecution)) {
        $Global:InPesterExecution = $false
    }
    if (-not (Test-Path variable:Global:PrereqsChecked)) {
        $Global:PrereqsChecked = $false
    }
    
    # Step 1: Install and import required modules
    Write-Log "Step 1: Installing required PowerShell modules" -Level Info
    Install-RequiredModule -ModuleName 'Az.Accounts'
    Install-RequiredModule -ModuleName 'Az.Resources'
    Install-RequiredModule -ModuleName 'Az.Network'
    Install-RequiredModule -ModuleName 'Microsoft.PowerPlatform.EnterprisePolicies'
    
    # Step 2: Authenticate to Azure
    Write-Log "Step 2: Authenticating to Azure" -Level Info
    
    $azContext = Get-AzContext
    if (-not $azContext) {
        Write-Log "Not connected to Azure. Initiating login..." -Level Warning
        Connect-AzAccount -SubscriptionId $SubscriptionId
    }
    else {
        Write-Log "Already connected to Azure as: $($azContext.Account.Id)" -Level Success
        
        # Ensure we're using the correct subscription
        if ($azContext.Subscription.Id -ne $SubscriptionId) {
            Write-Log "Switching to subscription: $SubscriptionId" -Level Info
            Set-AzContext -SubscriptionId $SubscriptionId
        }
    }
    
    # Test authentication by attempting a simple operation
    Write-Log "Verifying Azure authentication..." -Level Info
    try {
        $null = Get-AzResourceGroup -ErrorAction Stop | Select-Object -First 1
        Write-Log "Azure authentication successful" -Level Success
    }
    catch {
        if ($_.Exception.Message -like "*MFA*" -or $_.Exception.Message -like "*ClaimsChallenge*") {
            Write-Log "MFA authentication required. Please run the following command to authenticate:" -Level Error
            Write-Log "" -Level Info
            
            # Extract claims challenge if available
            if ($_.Exception.Response.Headers -and $_.Exception.Response.Headers['WWW-Authenticate']) {
                $wwwAuth = $_.Exception.Response.Headers['WWW-Authenticate']
                if ($wwwAuth -match 'claims="([^"]+)"') {
                    $claimsChallenge = $matches[1]
                    Write-Host "Connect-AzAccount -Tenant (Get-AzContext).Tenant.Id -ClaimsChallenge `"$claimsChallenge`"" -ForegroundColor Yellow
                }
            }
            else {
                Write-Host "Connect-AzAccount -Tenant (Get-AzContext).Tenant.Id" -ForegroundColor Yellow
            }
            
            Write-Log "" -Level Info
            Write-Log "After authenticating with MFA, re-run this script." -Level Info
            throw "MFA authentication required. Please authenticate and re-run the script."
        }
        else {
            throw
        }
    }
    
    # Step 3: Create or validate Resource Group
    Write-Log "Step 3: Validating resource group" -Level Info
    
    $resourceGroup = Invoke-AzOperationWithMFA -ScriptBlock {
        $rg = Get-AzResourceGroup -Name $ResourceGroupName -ErrorAction SilentlyContinue
        if (-not $rg) {
            Write-Log "Resource group '$ResourceGroupName' not found. Creating..." -Level Warning
            if ($PSCmdlet.ShouldProcess($ResourceGroupName, 'Create Resource Group')) {
                $rg = New-AzResourceGroup -Name $ResourceGroupName -Location $Location
                Write-Log "Resource group created successfully" -Level Success
            }
        }
        else {
            Write-Log "Resource group '$ResourceGroupName' already exists" -Level Success
        }
        return $rg
    }
    
    # Step 4: Create or validate Virtual Network (Primary Region)
    Write-Log "Step 4: Setting up primary virtual network" -Level Info
    
    $vnet = Invoke-AzOperationWithMFA -ScriptBlock {
        $vn = Get-AzVirtualNetwork -Name $VirtualNetworkName -ResourceGroupName $ResourceGroupName -ErrorAction SilentlyContinue
        if (-not $vn) {
            Write-Log "Virtual network '$VirtualNetworkName' not found. Creating..." -Level Warning
            if ($PSCmdlet.ShouldProcess($VirtualNetworkName, 'Create Virtual Network')) {
                $vn = New-AzVirtualNetwork `
                    -Name $VirtualNetworkName `
                    -ResourceGroupName $ResourceGroupName `
                    -Location $Location `
                    -AddressPrefix $AddressPrefix
                Write-Log "Virtual network created successfully" -Level Success
            }
        }
        else {
            Write-Log "Virtual network '$VirtualNetworkName' already exists" -Level Success
        }
        return $vn
    }
    
    # Step 5: Create or validate Subnet (Primary Region)
    Write-Log "Step 5: Setting up primary subnet" -Level Info
    
    $subnet = $vnet.Subnets | Where-Object { $_.Name -eq $SubnetName }
    if (-not $subnet) {
        Write-Log "Subnet '$SubnetName' not found. Creating..." -Level Warning
        if ($PSCmdlet.ShouldProcess($SubnetName, 'Create Subnet')) {
            $subnetConfig = Add-AzVirtualNetworkSubnetConfig `
                -Name $SubnetName `
                -VirtualNetwork $vnet `
                -AddressPrefix $SubnetAddressPrefix
            
            $vnet | Set-AzVirtualNetwork
            $vnet = Get-AzVirtualNetwork -Name $VirtualNetworkName -ResourceGroupName $ResourceGroupName
            $subnet = $vnet.Subnets | Where-Object { $_.Name -eq $SubnetName }
            Write-Log "Subnet created successfully" -Level Success
        }
    }
    else {
        Write-Log "Subnet '$SubnetName' already exists" -Level Success
    }
    
    # Step 6: Create NAT Gateway (if requested)
    if ($CreateNATGateway) {
        Write-Log "Step 6: Setting up NAT Gateway for public internet access" -Level Info
        
        $natGatewayName = "${VirtualNetworkName}-nat"
        $publicIpName = "${natGatewayName}-ip"
        
        # Create Public IP for NAT Gateway
        $publicIp = Get-AzPublicIpAddress -Name $publicIpName -ResourceGroupName $ResourceGroupName -ErrorAction SilentlyContinue
        if (-not $publicIp) {
            Write-Log "Creating public IP for NAT Gateway..." -Level Info
            if ($PSCmdlet.ShouldProcess($publicIpName, 'Create Public IP')) {
                $publicIp = New-AzPublicIpAddress `
                    -Name $publicIpName `
                    -ResourceGroupName $ResourceGroupName `
                    -Location $Location `
                    -AllocationMethod Static `
                    -Sku Standard
                Write-Log "Public IP created successfully" -Level Success
            }
        }
        
        # Create NAT Gateway
        $natGateway = Get-AzNatGateway -Name $natGatewayName -ResourceGroupName $ResourceGroupName -ErrorAction SilentlyContinue
        if (-not $natGateway) {
            Write-Log "Creating NAT Gateway..." -Level Info
            if ($PSCmdlet.ShouldProcess($natGatewayName, 'Create NAT Gateway')) {
                $natGateway = New-AzNatGateway `
                    -Name $natGatewayName `
                    -ResourceGroupName $ResourceGroupName `
                    -Location $Location `
                    -PublicIpAddress $publicIp `
                    -IdleTimeoutInMinutes 10 `
                    -Sku Standard
                
                # Associate NAT Gateway with Subnet
                $vnet = Get-AzVirtualNetwork -Name $VirtualNetworkName -ResourceGroupName $ResourceGroupName
                $subnet = $vnet.Subnets | Where-Object { $_.Name -eq $SubnetName }
                $subnet.NatGateway = $natGateway
                $vnet | Set-AzVirtualNetwork
                
                Write-Log "NAT Gateway created and associated with subnet" -Level Success
            }
        }
        else {
            Write-Log "NAT Gateway already exists" -Level Success
        }
    }
    
    # Step 7: Delegate Subnet to Power Platform (Primary Region)
    Write-Log "Step 7: Delegating primary subnet to Power Platform" -Level Info
    
    if ($PSCmdlet.ShouldProcess($SubnetName, 'Delegate Subnet to Power Platform')) {
        try {
            New-VnetForSubnetDelegation `
                -SubscriptionId $SubscriptionId `
                -ResourceGroupName $ResourceGroupName `
                -VirtualNetworkName $VirtualNetworkName `
                -SubnetName $SubnetName
            Write-Log "Primary subnet delegated successfully" -Level Success
        }
        catch {
            Write-Log "Warning: Subnet delegation may have already been configured: $_" -Level Warning
        }
    }
    
    # Step 8: Handle Secondary Region (if specified)
    $secondaryVnetId = $null
    if ($SecondaryRegion -and $SecondaryVirtualNetworkName -and $SecondarySubnetName) {
        Write-Log "Step 8: Setting up secondary region for dual-region geography" -Level Info
        
        # Create Secondary Virtual Network
        $secondaryVnet = Get-AzVirtualNetwork -Name $SecondaryVirtualNetworkName -ResourceGroupName $ResourceGroupName -ErrorAction SilentlyContinue
        if (-not $secondaryVnet) {
            Write-Log "Creating secondary virtual network '$SecondaryVirtualNetworkName' in $SecondaryRegion..." -Level Warning
            if ($PSCmdlet.ShouldProcess($SecondaryVirtualNetworkName, 'Create Secondary Virtual Network')) {
                $secondaryVnet = New-AzVirtualNetwork `
                    -Name $SecondaryVirtualNetworkName `
                    -ResourceGroupName $ResourceGroupName `
                    -Location $SecondaryRegion `
                    -AddressPrefix $SecondaryAddressPrefix
                Write-Log "Secondary virtual network created successfully" -Level Success
            }
        }
        else {
            Write-Log "Secondary virtual network already exists" -Level Success
        }
        
        # Create Secondary Subnet
        $secondarySubnet = $secondaryVnet.Subnets | Where-Object { $_.Name -eq $SecondarySubnetName }
        if (-not $secondarySubnet) {
            Write-Log "Creating secondary subnet '$SecondarySubnetName'..." -Level Warning
            if ($PSCmdlet.ShouldProcess($SecondarySubnetName, 'Create Secondary Subnet')) {
                Add-AzVirtualNetworkSubnetConfig `
                    -Name $SecondarySubnetName `
                    -VirtualNetwork $secondaryVnet `
                    -AddressPrefix $SecondarySubnetAddressPrefix
                
                $secondaryVnet | Set-AzVirtualNetwork
                $secondaryVnet = Get-AzVirtualNetwork -Name $SecondaryVirtualNetworkName -ResourceGroupName $ResourceGroupName
                Write-Log "Secondary subnet created successfully" -Level Success
            }
        }
        else {
            Write-Log "Secondary subnet already exists" -Level Success
        }
        
        # Create NAT Gateway for Secondary Region (if requested)
        if ($CreateNATGateway) {
            Write-Log "Setting up NAT Gateway for secondary region..." -Level Info
            
            $secondaryNatGatewayName = "${SecondaryVirtualNetworkName}-nat"
            $secondaryPublicIpName = "${secondaryNatGatewayName}-ip"
            
            $secondaryPublicIp = Get-AzPublicIpAddress -Name $secondaryPublicIpName -ResourceGroupName $ResourceGroupName -ErrorAction SilentlyContinue
            if (-not $secondaryPublicIp) {
                if ($PSCmdlet.ShouldProcess($secondaryPublicIpName, 'Create Secondary Public IP')) {
                    $secondaryPublicIp = New-AzPublicIpAddress `
                        -Name $secondaryPublicIpName `
                        -ResourceGroupName $ResourceGroupName `
                        -Location $SecondaryRegion `
                        -AllocationMethod Static `
                        -Sku Standard
                }
            }
            
            $secondaryNatGateway = Get-AzNatGateway -Name $secondaryNatGatewayName -ResourceGroupName $ResourceGroupName -ErrorAction SilentlyContinue
            if (-not $secondaryNatGateway) {
                if ($PSCmdlet.ShouldProcess($secondaryNatGatewayName, 'Create Secondary NAT Gateway')) {
                    $secondaryNatGateway = New-AzNatGateway `
                        -Name $secondaryNatGatewayName `
                        -ResourceGroupName $ResourceGroupName `
                        -Location $SecondaryRegion `
                        -PublicIpAddress $secondaryPublicIp `
                        -IdleTimeoutInMinutes 10 `
                        -Sku Standard
                    
                    $secondaryVnet = Get-AzVirtualNetwork -Name $SecondaryVirtualNetworkName -ResourceGroupName $ResourceGroupName
                    $secondarySubnet = $secondaryVnet.Subnets | Where-Object { $_.Name -eq $SecondarySubnetName }
                    $secondarySubnet.NatGateway = $secondaryNatGateway
                    $secondaryVnet | Set-AzVirtualNetwork
                    
                    Write-Log "Secondary NAT Gateway created and associated" -Level Success
                }
            }
        }
        
        # Delegate Secondary Subnet
        Write-Log "Delegating secondary subnet to Power Platform..." -Level Info
        if ($PSCmdlet.ShouldProcess($SecondarySubnetName, 'Delegate Secondary Subnet')) {
            try {
                New-VnetForSubnetDelegation `
                    -SubscriptionId $SubscriptionId `
                    -ResourceGroupName $ResourceGroupName `
                    -VirtualNetworkName $SecondaryVirtualNetworkName `
                    -SubnetName $SecondarySubnetName
                Write-Log "Secondary subnet delegated successfully" -Level Success
            }
            catch {
                Write-Log "Warning: Secondary subnet delegation may have already been configured: $_" -Level Warning
            }
        }
        
        $secondaryVnetId = $secondaryVnet.Id
    }
    
    # Step 9: Create Enterprise Policy
    Write-Log "Step 9: Creating enterprise policy" -Level Info
    
    $primaryVnetId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.Network/virtualNetworks/$VirtualNetworkName"
    
    if ($PSCmdlet.ShouldProcess($PolicyName, 'Create Enterprise Policy')) {
        try {
            if ($secondaryVnetId) {
                # Dual-region policy - create array of virtual network configurations
                Write-Log "Creating dual-region enterprise policy..." -Level Info
                
                $virtualNetworks = @(
                    @{
                        Id = $primaryVnetId
                        Subnet = @{ Name = $SubnetName }
                    },
                    @{
                        Id = $secondaryVnetId
                        Subnet = @{ Name = $SecondarySubnetName }
                    }
                )
                
                # For dual-region, use ARM deployment as PowerShell cmdlet doesn't support multiple VNets
                $policyTemplate = @{
                    '$schema' = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
                    contentVersion = "1.0.0.0"
                    resources = @(
                        @{
                            type = "Microsoft.PowerPlatform/enterprisePolicies"
                            apiVersion = "2020-10-30-preview"
                            name = $PolicyName
                            location = $PolicyLocation
                            kind = "NetworkInjection"
                            properties = @{
                                networkInjection = @{
                                    virtualNetworks = $virtualNetworks
                                }
                            }
                        }
                    )
                }
                
                $templateFile = [System.IO.Path]::GetTempFileName() + ".json"
                try {
                    $policyTemplate | ConvertTo-Json -Depth 10 | Out-File $templateFile -Encoding utf8
                    
                    # Deploy using ARM template (has built-in MFA handling)
                    New-AzResourceGroupDeployment `
                        -ResourceGroupName $ResourceGroupName `
                        -TemplateFile $templateFile `
                        -ErrorAction Stop | Out-Null
                }
                finally {
                    if (Test-Path $templateFile) {
                        Remove-Item $templateFile -Force
                    }
                }
                
                Write-Log "Dual-region enterprise policy created successfully" -Level Success
            }
            else {
                # Single-region policy
                Write-Log "Creating single-region enterprise policy..." -Level Info
                New-SubnetInjectionEnterprisePolicy `
                    -SubscriptionId $SubscriptionId `
                    -ResourceGroupName $ResourceGroupName `
                    -PolicyName $PolicyName `
                    -PolicyLocation $PolicyLocation `
                    -VirtualNetworkId $primaryVnetId `
                    -SubnetName $SubnetName
                Write-Log "Single-region enterprise policy created successfully" -Level Success
            }
        }
        catch {
            Write-Log "Error creating enterprise policy: $_" -Level Error
            throw
        }
    }
    
    # Step 10: Grant Read Access to Power Platform Administrators (if requested)
    if ($GrantAdminReadAccess) {
        Write-Log "Step 10: Granting read access to Power Platform administrators" -Level Info
        
        $policyArmId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.PowerPlatform/enterprisePolicies/$PolicyName"
        
        # Note: This typically requires assigning Reader role to the appropriate service principal or user group
        Write-Log "To grant read access, assign the 'Reader' role on the enterprise policy to Power Platform administrators using Azure Portal or:" -Level Info
        Write-Log "  New-AzRoleAssignment -ObjectId <USER_OR_GROUP_OBJECT_ID> -RoleDefinitionName 'Reader' -Scope '$policyArmId'" -Level Info
    }
    
    # Step 11: Link Policy to Power Platform Environment
    Write-Log "Step 11: Linking enterprise policy to Power Platform environment" -Level Info
    
    $policyArmId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.PowerPlatform/enterprisePolicies/$PolicyName"
    
    if ($PSCmdlet.ShouldProcess($EnvironmentId, 'Link Enterprise Policy to Environment')) {
        try {
            Enable-SubnetInjection `
                -EnvironmentId $EnvironmentId `
                -PolicyArmId $policyArmId
            Write-Log "Enterprise policy linked to environment successfully" -Level Success
        }
        catch {
            Write-Log "Error linking policy to environment: $_" -Level Error
            Write-Log "If you need to use a different account, run the command with -ForceAuth switch:" -Level Warning
            Write-Log "  Enable-SubnetInjection -EnvironmentId '$EnvironmentId' -PolicyArmId '$policyArmId' -ForceAuth" -Level Info
            throw
        }
    }
    
    # Final Summary
    Write-Log "=== Setup Complete ===" -Level Success
    Write-Log "" -Level Info
    Write-Log "Summary of created/configured resources:" -Level Info
    Write-Log "  Resource Group: $ResourceGroupName" -Level Info
    Write-Log "  Primary VNet: $VirtualNetworkName (Location: $Location)" -Level Info
    Write-Log "  Primary Subnet: $SubnetName ($SubnetAddressPrefix)" -Level Info
    if ($secondaryVnetId) {
        Write-Log "  Secondary VNet: $SecondaryVirtualNetworkName (Location: $SecondaryRegion)" -Level Info
        Write-Log "  Secondary Subnet: $SecondarySubnetName ($SecondarySubnetAddressPrefix)" -Level Info
    }
    Write-Log "  Enterprise Policy: $PolicyName" -Level Info
    Write-Log "  Policy ARM ID: $policyArmId" -Level Info
    Write-Log "  Linked Environment: $EnvironmentId" -Level Info
    Write-Log "" -Level Info
    Write-Log "Next steps:" -Level Info
    Write-Log "  1. Verify the environment is a Managed Environment" -Level Info
    Write-Log "  2. Ensure DNS is configured correctly (TCP port 53)" -Level Info
    Write-Log "  3. Test connectivity using: Test-NetworkConnectivity" -Level Info
    Write-Log "  4. Review firewall rules for any required public endpoints" -Level Info
    Write-Log "" -Level Info
    Write-Log "For troubleshooting, visit: https://learn.microsoft.com/en-us/troubleshoot/power-platform/administration/virtual-network" -Level Info
}
catch {
    Write-Log "Script execution failed: $_" -Level Error
    Write-Log "Stack Trace: $($_.ScriptStackTrace)" -Level Error
    exit 1
}
finally {
    Write-Log "Script execution completed" -Level Info
}

#endregion
