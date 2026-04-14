# Power Platform VNET Integration - Quick Start Guide

This folder contains everything you need to set up Virtual Network Integration for Power Platform.

## 📁 Files in This Package

### Main Script
- **`Setup-PowerPlatformVNETIntegration.ps1`** - The main automation script that sets up VNET integration

### Helper Scripts
- **`Get-VNETSetupInformation.ps1`** - Helps you gather required IDs and values
- **`example-parameters.ps1`** - Template file with parameter examples

### Documentation
- **`README-VNETIntegration.md`** - Comprehensive documentation and reference
- **`QUICKSTART.md`** - This file

## 🚀 Quick Start (3 Steps)

### Step 1: Gather Information
Run the helper script to find your subscription ID, environment ID, and other required values:

```powershell
.\Get-VNETSetupInformation.ps1
```

This will:
- ✅ Connect you to Azure and Power Platform
- ✅ List your subscriptions and environments
- ✅ Show you the required parameter values
- ✅ Generate an example command for you

### Step 2: Customize Your Parameters
Either edit `example-parameters.ps1` or prepare your command:

**Option A: Using Parameter File**
```powershell
# Edit example-parameters.ps1 with your values
code example-parameters.ps1

# Then run:
.\Setup-PowerPlatformVNETIntegration.ps1 @Parameters
```

**Option B: Direct Command**
```powershell
.\Setup-PowerPlatformVNETIntegration.ps1 `
    -SubscriptionId "YOUR-SUBSCRIPTION-ID" `
    -ResourceGroupName "PowerPlatform-VNET-RG" `
    -Location "eastus" `
    -VirtualNetworkName "powerplatform-vnet" `
    -SubnetName "powerplatform-subnet" `
    -PolicyName "powerplatform-policy" `
    -PolicyLocation "unitedstates" `
    -EnvironmentId "YOUR-ENVIRONMENT-ID" `
    -CreateNATGateway
```

### Step 3: Run the Setup
Execute the script and let it handle everything:

```powershell
# Test first (recommended)
.\Setup-PowerPlatformVNETIntegration.ps1 <parameters> -WhatIf

# Then run for real
.\Setup-PowerPlatformVNETIntegration.ps1 <parameters>
```

## ✅ What the Script Does Automatically

1. ✅ Installs required PowerShell modules
2. ✅ Authenticates to Azure and Power Platform
3. ✅ Creates resource group (if needed)
4. ✅ Creates virtual network (if needed)
5. ✅ Creates subnet (if needed)
6. ✅ Creates NAT Gateway (if requested)
7. ✅ Delegates subnet to Power Platform
8. ✅ Creates enterprise policy
9. ✅ Links policy to your environment

## 📋 Prerequisites Checklist

Before running the script, ensure:

- [ ] PowerShell 5.1 or PowerShell 7+ installed
- [ ] Running PowerShell as Administrator (for module installation)
- [ ] Network Contributor role in Azure subscription
- [ ] Power Platform Administrator role
- [ ] Environment is a **Managed Environment**
- [ ] Have your subscription ID and environment ID ready

## 🌍 Common Scenarios

### Scenario 1: Single Region (Simple)
Perfect for testing or single-region geographies:

```powershell
.\Setup-PowerPlatformVNETIntegration.ps1 `
    -SubscriptionId "..." `
    -ResourceGroupName "PP-VNET-RG" `
    -Location "eastus" `
    -VirtualNetworkName "pp-vnet" `
    -SubnetName "pp-subnet" `
    -PolicyName "pp-policy" `
    -PolicyLocation "unitedstates" `
    -EnvironmentId "..."
```

### Scenario 2: Dual Region (Production)
Required for United States and other multi-region geographies:

```powershell
.\Setup-PowerPlatformVNETIntegration.ps1 `
    -SubscriptionId "..." `
    -ResourceGroupName "PP-VNET-RG" `
    -Location "eastus" `
    -VirtualNetworkName "pp-vnet-east" `
    -SubnetName "pp-subnet" `
    -SecondaryRegion "westus" `
    -SecondaryVirtualNetworkName "pp-vnet-west" `
    -SecondarySubnetName "pp-subnet" `
    -PolicyName "pp-policy" `
    -PolicyLocation "unitedstates" `
    -EnvironmentId "..." `
    -CreateNATGateway
```

### Scenario 3: Using Existing Resources
If you already have VNets, the script will use them:

```powershell
.\Setup-PowerPlatformVNETIntegration.ps1 `
    -SubscriptionId "..." `
    -ResourceGroupName "ExistingRG" `
    -Location "eastus" `
    -VirtualNetworkName "existing-vnet" `
    -SubnetName "new-pp-subnet" `
    -PolicyName "pp-policy" `
    -PolicyLocation "unitedstates" `
    -EnvironmentId "..."
```

## 🗺️ Geography and Region Mapping

| Geography | Policy Location | Primary Region | Secondary Region |
|-----------|----------------|----------------|------------------|
| United States | `unitedstates` | `eastus` | `westus` |
| Europe | `europe` | `northeurope` | `westeurope` |
| Asia Pacific | `asia` | `southeastasia` | `eastasia` |
| United Kingdom | `unitedkingdom` | `uksouth` | `ukwest` |
| Australia | `australia` | `australiaeast` | `australiasoutheast` |
| Japan | `japan` | `japaneast` | `japanwest` |
| Canada | `canada` | `canadacentral` | `canadaeast` |
| India | `india` | `centralindia` | `southindia` |

## 🔍 Verification

After the script completes, verify:

### 1. Check Azure Resources
```powershell
# Check resource group
Get-AzResourceGroup -Name "PowerPlatform-VNET-RG"

# Check virtual network
Get-AzVirtualNetwork -Name "powerplatform-vnet" -ResourceGroupName "PowerPlatform-VNET-RG"

# Check enterprise policy
Get-AzResource -ResourceType "Microsoft.PowerPlatform/enterprisePolicies"
```

### 2. Check Subnet Delegation
```powershell
$vnet = Get-AzVirtualNetwork -Name "powerplatform-vnet" -ResourceGroupName "PowerPlatform-VNET-RG"
$vnet.Subnets | Select-Object Name, @{Name='Delegation';Expression={$_.Delegations.ServiceName}}
```

### 3. Test Connectivity
Use the diagnostic tool provided by Power Platform:
```powershell
Test-NetworkConnectivity -EnvironmentId "YOUR-ENVIRONMENT-ID"
```

## 🆘 Troubleshooting

### "Module not found"
Run PowerShell as Administrator and ensure you have internet access.

### "Insufficient permissions"
- Azure: Need Network Contributor role or higher
- Power Platform: Need Power Platform Administrator role

### "Subnet delegation failed"
This is usually a warning if the subnet was previously delegated. The script will continue.

### "Authentication failed when linking policy"
Run the Enable-SubnetInjection command manually with -ForceAuth:
```powershell
Enable-SubnetInjection `
    -EnvironmentId "YOUR-ENVIRONMENT-ID" `
    -PolicyArmId "/subscriptions/.../enterprisePolicies/pp-policy" `
    -ForceAuth
```

### "Environment is not a Managed Environment"
Convert your environment:
1. Go to [Power Platform Admin Center](https://admin.powerplatform.microsoft.com)
2. Select your environment > Settings > Features
3. Enable "Managed Environment"

## 📚 Additional Resources

- **Full Documentation**: See `README-VNETIntegration.md`
- **Microsoft Docs**: https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure
- **Troubleshooting Guide**: https://learn.microsoft.com/en-us/troubleshoot/power-platform/administration/virtual-network
- **Community**: [Power Platform Virtual Network Viva Engage](https://engage.cloud.microsoft/main/org/microsoft.com/groups/eyJfdHlwZSI6Ikdyb3VwIiwiaWQiOiIyNDY2NTkxNzAzMDQifQ)

## 💡 Tips

### Use WhatIf for Safety
Always test first:
```powershell
.\Setup-PowerPlatformVNETIntegration.ps1 <parameters> -WhatIf
```

### Keep Parameters in a File
Easier to manage and repeat:
```powershell
# Save to params.ps1
$Parameters = @{
    SubscriptionId = "..."
    # ... more parameters
}

# Run with
.\Setup-PowerPlatformVNETIntegration.ps1 @Parameters
```

### Subnet Sizing Matters
- Small/Test: `/27` (30 IPs)
- Medium/Prod: `/24` (254 IPs) - **Default**
- Large/Multi-env: `/23` (510 IPs)
- Enterprise: `/22` (1022 IPs)

### NAT Gateway for Internet Access
If your apps need to call public APIs, use:
```powershell
-CreateNATGateway
```

## 📞 Support

If you encounter issues:

1. Review the detailed logs from the script
2. Check `README-VNETIntegration.md` for detailed troubleshooting
3. Run `Get-VNETSetupInformation.ps1` to validate your configuration
4. Visit the Microsoft Docs troubleshooting page
5. Join the Power Platform Virtual Network community

---

**Ready to get started?**

```powershell
# Step 1: Gather info
.\Get-VNETSetupInformation.ps1

# Step 2: Run setup
.\Setup-PowerPlatformVNETIntegration.ps1 <your-parameters>
```

Happy automating! 🚀
# power-platform-vnet-integration
