# Power Platform VNET Integration Setup Script

This PowerShell script automates the setup of Virtual Network Integration for Power Platform environments as documented at:
https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure

## Prerequisites

Before running this script, ensure you have:

1. **PowerShell Environment**:
   - Windows PowerShell 5.1 or PowerShell Core 7+
   - Administrator privileges (required for module installation)

2. **Azure Permissions**:
   - Network Contributor role (or equivalent) in Azure subscription
   - Access to create/manage Azure resources

3. **Power Platform Permissions**:
   - Power Platform Administrator role
   - Environment must be a Managed Environment

4. **Required Information**:
   - Azure subscription ID
   - Power Platform environment ID
   - Preferred Azure region(s)
   - Network address ranges (or use defaults)

## Features

✅ **Automatic Module Installation**: Installs and imports required PowerShell modules

✅ **Azure Authentication**: Handles authentication to both Azure and Power Platform

✅ **Resource Creation**: Creates resources if they don't exist (Resource Group, VNet, Subnet)

✅ **Dual-Region Support**: Supports both single and dual-region geography configurations

✅ **NAT Gateway**: Optional NAT Gateway creation for public internet access

✅ **Subnet Delegation**: Automatically delegates subnets to Power Platform

✅ **Enterprise Policy**: Creates and links enterprise policy to environment

✅ **Error Handling**: Comprehensive error handling and logging

✅ **WhatIf Support**: Test the script without making changes using `-WhatIf`

## Quick Start

### Single Region Setup (Basic)

```powershell
.\Setup-PowerPlatformVNETIntegration.ps1 `
    -SubscriptionId "12345678-1234-1234-1234-123456789012" `
    -ResourceGroupName "PowerPlatform-VNET-RG" `
    -Location "eastus" `
    -VirtualNetworkName "powerplatform-vnet" `
    -SubnetName "powerplatform-subnet" `
    -PolicyName "powerplatform-policy" `
    -PolicyLocation "unitedstates" `
    -EnvironmentId "00000000-0000-0000-0000-000000000000"
```

### Dual Region Setup with NAT Gateway

```powershell
.\Setup-PowerPlatformVNETIntegration.ps1 `
    -SubscriptionId "12345678-1234-1234-1234-123456789012" `
    -ResourceGroupName "PowerPlatform-VNET-RG" `
    -Location "eastus" `
    -VirtualNetworkName "powerplatform-vnet-eastus" `
    -SubnetName "powerplatform-subnet" `
    -SecondaryRegion "westus" `
    -SecondaryVirtualNetworkName "powerplatform-vnet-westus" `
    -SecondarySubnetName "powerplatform-subnet" `
    -PolicyName "powerplatform-policy" `
    -PolicyLocation "unitedstates" `
    -EnvironmentId "00000000-0000-0000-0000-000000000000" `
    -CreateNATGateway `
    -GrantAdminReadAccess
```

### Test Without Making Changes

```powershell
.\Setup-PowerPlatformVNETIntegration.ps1 `
    -SubscriptionId "12345678-1234-1234-1234-123456789012" `
    -ResourceGroupName "PowerPlatform-VNET-RG" `
    -Location "eastus" `
    -VirtualNetworkName "powerplatform-vnet" `
    -SubnetName "powerplatform-subnet" `
    -PolicyName "powerplatform-policy" `
    -PolicyLocation "unitedstates" `
    -EnvironmentId "00000000-0000-0000-0000-000000000000" `
    -WhatIf
```

## Parameters

### Required Parameters

| Parameter | Description | Example |
|-----------|-------------|---------|
| `SubscriptionId` | Azure subscription ID | `12345678-1234-1234-1234-123456789012` |
| `ResourceGroupName` | Azure resource group name | `PowerPlatform-VNET-RG` |
| `Location` | Primary Azure region | `eastus` |
| `VirtualNetworkName` | Primary VNet name | `powerplatform-vnet` |
| `SubnetName` | Primary subnet name | `powerplatform-subnet` |
| `PolicyName` | Enterprise policy name | `powerplatform-policy` |
| `PolicyLocation` | Power Platform geography | `unitedstates` |
| `EnvironmentId` | Power Platform environment ID | `00000000-0000-0000-0000-000000000000` |

### Optional Parameters

| Parameter | Description | Default | Example |
|-----------|-------------|---------|---------|
| `AddressPrefix` | Primary VNet CIDR | `10.0.0.0/16` | `10.0.0.0/16` |
| `SubnetAddressPrefix` | Primary subnet CIDR | `10.0.0.0/24` | `10.0.0.0/24` |
| `SecondaryRegion` | Secondary Azure region | - | `westus` |
| `SecondaryVirtualNetworkName` | Secondary VNet name | - | `powerplatform-vnet-westus` |
| `SecondarySubnetName` | Secondary subnet name | - | `powerplatform-subnet` |
| `SecondaryAddressPrefix` | Secondary VNet CIDR | `10.1.0.0/16` | `10.1.0.0/16` |
| `SecondarySubnetAddressPrefix` | Secondary subnet CIDR | `10.1.0.0/24` | `10.1.0.0/24` |
| `CreateNATGateway` | Create NAT Gateway | `$false` | `-CreateNATGateway` |
| `GrantAdminReadAccess` | Grant admin read access | `$false` | `-GrantAdminReadAccess` |

## Policy Locations

Valid values for `-PolicyLocation`:

- `unitedstates` (requires eastus + westus)
- `europe`
- `asia`
- `australia`
- `india`
- `japan`
- `canada`
- `southamerica`
- `unitedkingdom`
- `france`
- `germany`
- `unitedarabemirates`
- `switzerland`
- `norway`
- `southafrica`
- `singapore`
- `korea`

**Note**: Some geographies require dual-region setup (e.g., United States requires both eastus and westus).

## Finding Your Environment ID

You can find your Power Platform environment ID using:

```powershell
# Install Power Platform Admin module (if not already installed)
Install-Module -Name Microsoft.PowerApps.Administration.PowerShell

# Connect to Power Platform
Add-PowerAppsAccount

# List environments
Get-AdminPowerAppEnvironment | Select-Object DisplayName, EnvironmentName
```

The `EnvironmentName` is your Environment ID.

## Subnet Sizing Guidance

The script defaults to `/24` (254 usable IPs) for subnets. Consider larger subnets if:

- You plan to use the same subnet for multiple Power Platform environments
- You have high-scale scenarios with many concurrent operations
- You want future flexibility

Recommended subnet sizes:
- **Small/Test**: `/27` (30 IPs)
- **Medium/Production**: `/24` (254 IPs) - **Default**
- **Large/Multi-Environment**: `/23` (510 IPs)
- **Enterprise**: `/22` (1022 IPs)

See: [Estimating subnet size for Power Platform environments](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-overview#estimating-subnet-size-for-power-platform-environments)

## Important Notes

### Dual-Region Requirements

For geographies that support multiple Azure regions (e.g., United States with eastus/westus), you **must** create two virtual networks in different regions. Use the secondary region parameters:

```powershell
-SecondaryRegion "westus" `
-SecondaryVirtualNetworkName "powerplatform-vnet-westus" `
-SecondarySubnetName "powerplatform-subnet"
```

### NAT Gateway for Public Internet

If your Power Platform components need to access public internet endpoints, use the `-CreateNATGateway` switch. This creates an Azure NAT Gateway and associates it with your subnet(s).

### DNS Configuration

Power Platform performs active health checks on TCP port 53 to your DNS server. Ensure:
- DNS is configured correctly in your VNet
- Firewall rules allow TCP port 53 from the delegated subnet
- You can test connectivity with `Test-NetworkConnectivity`

### Managed Environments

The environment **must** be a Managed Environment. To convert an environment:

```powershell
# Using Power Platform Admin Center
# Navigate to Environments > [Your Environment] > Settings > Features
# Enable "Managed Environment"
```

## Troubleshooting

### Authentication Issues

If you encounter authentication issues when linking the policy:

```powershell
Enable-SubnetInjection `
    -EnvironmentId "00000000-0000-0000-0000-000000000000" `
    -PolicyArmId "/subscriptions/.../enterprisePolicies/myPolicy" `
    -ForceAuth
```

### Module Installation Errors

Run PowerShell as Administrator and ensure you have internet connectivity:

```powershell
# Update PowerShellGet
Install-Module PowerShellGet -Force -AllowClobber

# Then re-run the script
```

### Permission Errors

Verify you have the required roles:

```powershell
# Azure - Check role assignments
Get-AzRoleAssignment -SignInName your.email@domain.com

# Power Platform - Check admin roles in Microsoft 365 admin center
```

### Subnet Delegation Already Exists

If you see warnings about subnet delegation, this is normal if the subnet was previously delegated. The script will continue.

### Testing Network Connectivity

After setup, test connectivity:

```powershell
# This command is provided by Microsoft.PowerPlatform.EnterprisePolicies
Test-NetworkConnectivity `
    -EnvironmentId "00000000-0000-0000-0000-000000000000"
```

## Post-Setup Verification

1. **Verify Policy Creation**:
   ```powershell
   Get-AzResource -ResourceType "Microsoft.PowerPlatform/enterprisePolicies"
   ```

2. **Check Subnet Delegation**:
   ```powershell
   $vnet = Get-AzVirtualNetwork -Name "powerplatform-vnet" -ResourceGroupName "PowerPlatform-VNET-RG"
   $vnet.Subnets | Select-Object Name, Delegations
   ```

3. **Test Environment Connectivity**:
   - Review Power Platform admin center
   - Test apps and flows to ensure they can reach private resources
   - Monitor for any connectivity issues

## Resources

- [Official Documentation](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure)
- [VNET Support Overview](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-overview)
- [Troubleshooting Guide](https://learn.microsoft.com/en-us/troubleshoot/power-platform/administration/virtual-network)
- [Azure Virtual Networks](https://learn.microsoft.com/en-us/azure/virtual-network/virtual-networks-overview)
- [Power Platform Viva Engage Community](https://engage.cloud.microsoft/main/org/microsoft.com/groups/eyJfdHlwZSI6Ikdyb3VwIiwiaWQiOiIyNDY2NTkxNzAzMDQifQ)

## Support

For issues or questions:
1. Review the [troubleshooting documentation](https://learn.microsoft.com/en-us/troubleshoot/power-platform/administration/virtual-network)
2. Check the script's detailed log output
3. Join the Power Platform Virtual Network community on Viva Engage
4. Contact Microsoft Support if needed

## License

This script is provided as-is for educational and automation purposes.
