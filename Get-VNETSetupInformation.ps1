<#
.SYNOPSIS
    Helper script to gather required information for VNET Integration setup.

.DESCRIPTION
    This script helps you find the necessary IDs and values needed to run
    the Setup-PowerPlatformVNETIntegration.ps1 script.

.EXAMPLE
    .\Get-VNETSetupInformation.ps1

.NOTES
    Author: PowerShell Script Generator
    Date: April 13, 2026
#>

[CmdletBinding()]
param()

# Color-coded output
function Write-Info {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Cyan
}

function Write-Success {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Green
}

function Write-Warning {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Yellow
}

function Write-Header {
    param([string]$Message)
    Write-Host "`n$('=' * 80)" -ForegroundColor Magenta
    Write-Host $Message -ForegroundColor Magenta
    Write-Host $('=' * 80) -ForegroundColor Magenta
}

try {
    Write-Header "Power Platform VNET Integration - Information Gathering Tool"
    
    # Step 1: Check Azure Connection
    Write-Header "STEP 1: Azure Subscription Information"
    
    Write-Info "Checking Azure connection..."
    
    try {
        $azContext = Get-AzContext
        if (-not $azContext) {
            Write-Warning "Not connected to Azure. Connecting now..."
            Connect-AzAccount
            $azContext = Get-AzContext
        }
        
        Write-Success "✓ Connected to Azure as: $($azContext.Account.Id)"
        Write-Success "✓ Current Subscription: $($azContext.Subscription.Name)"
        Write-Info "  Subscription ID: $($azContext.Subscription.Id)"
    }
    catch {
        Write-Warning "Azure PowerShell module not found. Installing..."
        Install-Module -Name Az.Accounts -Scope CurrentUser -Force
        Import-Module Az.Accounts
        Connect-AzAccount
        $azContext = Get-AzContext
    }
    
    # List all subscriptions
    Write-Info "`nAvailable Azure Subscriptions:"
    $subscriptions = Get-AzSubscription
    $subscriptions | Format-Table -Property Name, Id, State -AutoSize
    
    Write-Info "Copy the Subscription ID you want to use for the -SubscriptionId parameter"
    
    # Step 2: List Azure Locations
    Write-Header "STEP 2: Azure Regions"
    
    Write-Info "Common Azure regions for Power Platform VNET Integration:"
    Write-Host ""
    
    $commonRegions = @(
        @{Geography = "United States"; Primary = "eastus"; Secondary = "westus"},
        @{Geography = "Europe"; Primary = "northeurope"; Secondary = "westeurope"},
        @{Geography = "Asia Pacific"; Primary = "southeastasia"; Secondary = "eastasia"},
        @{Geography = "United Kingdom"; Primary = "uksouth"; Secondary = "ukwest"},
        @{Geography = "Canada"; Primary = "canadacentral"; Secondary = "canadaeast"},
        @{Geography = "Australia"; Primary = "australiaeast"; Secondary = "australiasoutheast"},
        @{Geography = "Japan"; Primary = "japaneast"; Secondary = "japanwest"},
        @{Geography = "India"; Primary = "centralindia"; Secondary = "southindia"}
    )
    
    $commonRegions | ForEach-Object {
        Write-Host "  $($_.Geography):" -ForegroundColor Yellow
        Write-Host "    Primary:   $($_.Primary)" -ForegroundColor White
        if ($_.Secondary) {
            Write-Host "    Secondary: $($_.Secondary)" -ForegroundColor White
        }
        Write-Host ""
    }
    
    Write-Info "Use these for -Location and -SecondaryRegion parameters"
    
    # Step 3: Check Power Platform Module
    Write-Header "STEP 3: Power Platform Environment Information"
    
    try {
        Import-Module Microsoft.PowerApps.Administration.PowerShell -ErrorAction Stop
        Write-Success "✓ Power Platform module loaded"
    }
    catch {
        Write-Warning "Power Platform module not found. Installing..."
        Install-Module -Name Microsoft.PowerApps.Administration.PowerShell -Scope CurrentUser -Force
        Import-Module Microsoft.PowerApps.Administration.PowerShell
        Write-Success "✓ Power Platform module installed and loaded"
    }
    
    # Check Power Platform connection
    Write-Info "`nChecking Power Platform connection..."
    
    try {
        # Try to get environments without prompting
        $environments = Get-AdminPowerAppEnvironment -ErrorAction SilentlyContinue
        if (-not $environments) {
            throw "Not connected"
        }
        Write-Success "✓ Already connected to Power Platform"
    }
    catch {
        Write-Warning "Not connected to Power Platform. Connecting now..."
        Add-PowerAppsAccount
        $environments = Get-AdminPowerAppEnvironment
    }
    
    # List environments
    Write-Info "`nPower Platform Environments:"
    Write-Host ""
    
    $environments | ForEach-Object {
        $isManagedEnv = if ($_.Internal.properties.governanceConfiguration.protectionLevel -eq "Standard") { "✓ MANAGED" } else { "⚠ NOT MANAGED" }
        $color = if ($_.Internal.properties.governanceConfiguration.protectionLevel -eq "Standard") { "Green" } else { "Yellow" }
        
        Write-Host "  Display Name: " -NoNewline
        Write-Host $_.DisplayName -ForegroundColor White
        Write-Host "  Environment ID: " -NoNewline
        Write-Host $_.EnvironmentName -ForegroundColor Cyan
        Write-Host "  Region: " -NoNewline
        Write-Host $_.Location -ForegroundColor White
        Write-Host "  Type: " -NoNewline
        Write-Host $_.EnvironmentType -ForegroundColor White
        Write-Host "  Managed: " -NoNewline
        Write-Host $isManagedEnv -ForegroundColor $color
        Write-Host ""
    }
    
    Write-Info "Copy the Environment ID (EnvironmentName) for the -EnvironmentId parameter"
    Write-Warning "⚠ IMPORTANT: The environment MUST be a Managed Environment!"
    Write-Info "  To enable Managed Environment:"
    Write-Info "  1. Go to Power Platform Admin Center (https://admin.powerplatform.microsoft.com)"
    Write-Info "  2. Select your environment > Settings > Features"
    Write-Info "  3. Enable 'Managed Environment'"
    
    # Step 4: Policy Location Mapping
    Write-Header "STEP 4: Policy Location Values"
    
    Write-Info "Power Platform Geography to Policy Location mapping:"
    Write-Host ""
    
    $policyLocations = @(
        @{Region = "United States"; PolicyLocation = "unitedstates"; Regions = "eastus, westus"},
        @{Region = "Europe"; PolicyLocation = "europe"; Regions = "northeurope, westeurope"},
        @{Region = "Asia Pacific"; PolicyLocation = "asia"; Regions = "southeastasia, eastasia"},
        @{Region = "Australia"; PolicyLocation = "australia"; Regions = "australiaeast, australiasoutheast"},
        @{Region = "United Kingdom"; PolicyLocation = "unitedkingdom"; Regions = "uksouth, ukwest"},
        @{Region = "India"; PolicyLocation = "india"; Regions = "centralindia, southindia"},
        @{Region = "Japan"; PolicyLocation = "japan"; Regions = "japaneast, japanwest"},
        @{Region = "Canada"; PolicyLocation = "canada"; Regions = "canadacentral, canadaeast"},
        @{Region = "South America"; PolicyLocation = "southamerica"; Regions = "brazilsouth"},
        @{Region = "France"; PolicyLocation = "france"; Regions = "francecentral, francesouth"},
        @{Region = "Germany"; PolicyLocation = "germany"; Regions = "germanywestcentral"},
        @{Region = "UAE"; PolicyLocation = "unitedarabemirates"; Regions = "uaenorth"},
        @{Region = "Switzerland"; PolicyLocation = "switzerland"; Regions = "switzerlandnorth"},
        @{Region = "Norway"; PolicyLocation = "norway"; Regions = "norwayeast"},
        @{Region = "South Africa"; PolicyLocation = "southafrica"; Regions = "southafricanorth"},
        @{Region = "Singapore"; PolicyLocation = "singapore"; Regions = "southeastasia"},
        @{Region = "Korea"; PolicyLocation = "korea"; Regions = "koreacentral, koreasouth"}
    )
    
    $policyLocations | ForEach-Object {
        Write-Host "  $($_.Region):" -ForegroundColor Yellow
        Write-Host "    -PolicyLocation: " -NoNewline
        Write-Host $_.PolicyLocation -ForegroundColor Cyan
        Write-Host "    Azure Regions: " -NoNewline
        Write-Host $_.Regions -ForegroundColor White
        Write-Host ""
    }
    
    # Step 5: Check Existing Resources
    Write-Header "STEP 5: Existing Azure Resources"
    
    Write-Info "Checking for existing Virtual Networks in current subscription..."
    $vnets = Get-AzVirtualNetwork
    
    if ($vnets) {
        Write-Success "✓ Found $($vnets.Count) virtual network(s)"
        Write-Host ""
        $vnets | ForEach-Object {
            Write-Host "  VNet: " -NoNewline
            Write-Host $_.Name -ForegroundColor Cyan
            Write-Host "    Resource Group: $($_.ResourceGroupName)" -ForegroundColor White
            Write-Host "    Location: $($_.Location)" -ForegroundColor White
            Write-Host "    Address Space: $($_.AddressSpace.AddressPrefixes -join ', ')" -ForegroundColor White
            if ($_.Subnets) {
                Write-Host "    Subnets:" -ForegroundColor White
                $_.Subnets | ForEach-Object {
                    $delegation = if ($_.Delegations.Count -gt 0) { "✓ Delegated to: $($_.Delegations[0].ServiceName)" } else { "Not delegated" }
                    Write-Host "      - $($_.Name) ($($_.AddressPrefix)) - $delegation" -ForegroundColor Gray
                }
            }
            Write-Host ""
        }
        Write-Info "You can use existing VNets with the script, or create new ones"
    }
    else {
        Write-Info "No existing virtual networks found. The script will create them."
    }
    
    # Step 6: Generate Example Command
    Write-Header "STEP 6: Example Command"
    
    Write-Info "Based on your current context, here's an example command:"
    Write-Host ""
    
    $exampleSubscriptionId = $azContext.Subscription.Id
    $exampleEnvironmentId = if ($environments -and $environments.Count -gt 0) { $environments[0].EnvironmentName } else { "YOUR-ENVIRONMENT-ID" }
    
    $exampleCommand = @"
.\Setup-PowerPlatformVNETIntegration.ps1 ``
    -SubscriptionId "$exampleSubscriptionId" ``
    -ResourceGroupName "PowerPlatform-VNET-RG" ``
    -Location "eastus" ``
    -VirtualNetworkName "powerplatform-vnet" ``
    -SubnetName "powerplatform-subnet" ``
    -PolicyName "powerplatform-policy" ``
    -PolicyLocation "unitedstates" ``
    -EnvironmentId "$exampleEnvironmentId" ``
    -CreateNATGateway
"@
    
    Write-Host $exampleCommand -ForegroundColor Green
    Write-Host ""
    
    Write-Info "For dual-region setup, add:"
    $dualRegionAdd = @"
    -SecondaryRegion "westus" ``
    -SecondaryVirtualNetworkName "powerplatform-vnet-westus" ``
    -SecondarySubnetName "powerplatform-subnet"
"@
    Write-Host $dualRegionAdd -ForegroundColor Yellow
    
    # Step 7: Summary and Next Steps
    Write-Header "SUMMARY - Required Information Collected"
    
    Write-Success "✓ Subscription ID: $exampleSubscriptionId"
    if ($environments -and $environments.Count -gt 0) {
        Write-Success "✓ Found $($environments.Count) Power Platform environment(s)"
    }
    Write-Success "✓ Azure connection active"
    
    Write-Host ""
    Write-Header "NEXT STEPS"
    Write-Info "1. Review the example command above"
    Write-Info "2. Ensure your environment is a Managed Environment"
    Write-Info "3. Verify you have Network Contributor role in Azure"
    Write-Info "4. Verify you have Power Platform Administrator role"
    Write-Info "5. Customize and run the Setup-PowerPlatformVNETIntegration.ps1 script"
    Write-Info "6. (Optional) Use example-parameters.ps1 for parameter management"
    Write-Host ""
    
    Write-Success "Information gathering complete!"
    
}
catch {
    Write-Host "`nError: $_" -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor Red
    exit 1
}
