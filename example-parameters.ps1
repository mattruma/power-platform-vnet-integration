# Example parameter file for Setup-PowerPlatformVNETIntegration.ps1
# Copy this file, update the values, and run:
# .\Setup-PowerPlatformVNETIntegration.ps1 @Parameters

# =============================================================================
# SINGLE REGION EXAMPLE (Basic Setup)
# =============================================================================

$Parameters = @{
    # Required Parameters
    SubscriptionId      = "12345678-1234-1234-1234-123456789012"  # Your Azure subscription ID
    ResourceGroupName   = "PowerPlatform-VNET-RG"                 # Resource group (created if doesn't exist)
    Location            = "eastus"                                # Primary Azure region
    VirtualNetworkName  = "powerplatform-vnet"                    # VNet name (created if doesn't exist)
    SubnetName          = "powerplatform-subnet"                  # Subnet name (created if doesn't exist)
    PolicyName          = "powerplatform-policy"                  # Enterprise policy name
    PolicyLocation      = "unitedstates"                          # Power Platform geography
    EnvironmentId       = "00000000-0000-0000-0000-000000000000"  # Your Power Platform environment ID
    
    # Optional Network Configuration (uncomment to customize)
    # AddressPrefix             = "10.0.0.0/16"                   # VNet address space
    # SubnetAddressPrefix       = "10.0.0.0/24"                   # Subnet address range
    
    # Optional Features (uncomment to enable)
    # CreateNATGateway          = $true                           # Create NAT Gateway for internet access
    # GrantAdminReadAccess      = $true                           # Grant read access to PP admins
}

# Run the script with these parameters
# .\Setup-PowerPlatformVNETIntegration.ps1 @Parameters


# =============================================================================
# DUAL REGION EXAMPLE (Production Setup with NAT Gateway)
# =============================================================================

<#
$Parameters = @{
    # Required Parameters
    SubscriptionId              = "12345678-1234-1234-1234-123456789012"
    ResourceGroupName           = "PowerPlatform-VNET-RG"
    Location                    = "eastus"
    VirtualNetworkName          = "powerplatform-vnet-eastus"
    SubnetName                  = "powerplatform-subnet"
    PolicyName                  = "powerplatform-policy"
    PolicyLocation              = "unitedstates"
    EnvironmentId               = "00000000-0000-0000-0000-000000000000"
    
    # Secondary Region Parameters (Required for multi-region geographies)
    SecondaryRegion             = "westus"
    SecondaryVirtualNetworkName = "powerplatform-vnet-westus"
    SecondarySubnetName         = "powerplatform-subnet"
    
    # Network Configuration
    AddressPrefix               = "10.0.0.0/16"
    SubnetAddressPrefix         = "10.0.0.0/24"
    SecondaryAddressPrefix      = "10.1.0.0/16"
    SecondarySubnetAddressPrefix= "10.1.0.0/24"
    
    # Features
    CreateNATGateway            = $true
    GrantAdminReadAccess        = $true
}

.\Setup-PowerPlatformVNETIntegration.ps1 @Parameters
#>


# =============================================================================
# CUSTOM SUBNET SIZE EXAMPLE (Large Enterprise)
# =============================================================================

<#
$Parameters = @{
    SubscriptionId              = "12345678-1234-1234-1234-123456789012"
    ResourceGroupName           = "PowerPlatform-VNET-RG"
    Location                    = "eastus"
    VirtualNetworkName          = "powerplatform-vnet"
    SubnetName                  = "powerplatform-subnet"
    PolicyName                  = "powerplatform-policy"
    PolicyLocation              = "unitedstates"
    EnvironmentId               = "00000000-0000-0000-0000-000000000000"
    
    # Larger subnet for multiple environments or high scale
    AddressPrefix               = "10.0.0.0/16"
    SubnetAddressPrefix         = "10.0.0.0/22"    # /22 = 1022 usable IPs
    
    CreateNATGateway            = $true
}

.\Setup-PowerPlatformVNETIntegration.ps1 @Parameters
#>


# =============================================================================
# TEST MODE EXAMPLE (WhatIf - no changes made)
# =============================================================================

<#
$Parameters = @{
    SubscriptionId      = "12345678-1234-1234-1234-123456789012"
    ResourceGroupName   = "PowerPlatform-VNET-RG"
    Location            = "eastus"
    VirtualNetworkName  = "powerplatform-vnet"
    SubnetName          = "powerplatform-subnet"
    PolicyName          = "powerplatform-policy"
    PolicyLocation      = "unitedstates"
    EnvironmentId       = "00000000-0000-0000-0000-000000000000"
    WhatIf              = $true                    # Test mode - no changes applied
}

.\Setup-PowerPlatformVNETIntegration.ps1 @Parameters
#>


# =============================================================================
# HOW TO FIND YOUR VALUES
# =============================================================================

<#

1. SUBSCRIPTION ID:
   Azure Portal > Subscriptions > Select your subscription > Overview
   OR: Get-AzSubscription | Select-Object Name, Id

2. ENVIRONMENT ID:
   Install-Module -Name Microsoft.PowerApps.Administration.PowerShell
   Add-PowerAppsAccount
   Get-AdminPowerAppEnvironment | Select-Object DisplayName, EnvironmentName

3. POLICY LOCATION:
   Match your Power Platform region to the geography:
   - United States → "unitedstates"
   - Europe → "europe"
   - Asia Pacific → "asia"
   - See README for full list

4. AZURE REGIONS:
   For United States geography:
   - Primary: eastus
   - Secondary: westus
   
   For other geographies, refer to:
   https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-overview#supported-regions

#>
