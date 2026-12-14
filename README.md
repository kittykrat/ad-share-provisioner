# ad-share-provisioner
A modular PowerShell framework to automate Active Directory group provisioning, directory template deployment, and dynamic NTFS permission management via JSON configurations.

## Architecture

The framework is designed to operate within a Windows-based enterprise infrastructure.

### Infrastructure Components

- Windows Server
- Active Directory Domain Services (AD DS)
- Windows File Server
- Exchange Server (if Exchange functionality is used)

### Prerequisites

- Windows PowerShell 5.1 or compatible PowerShell version
- Active Directory PowerShell module
- Network connectivity to domain controllers
- Access to the target file server
- Appropriate Active Directory permissions
- Appropriate NTFS permissions

### Optional Dependencies

Exchange Management Shell (required only for Exchange-related operations)

## Security Considerations
The framework requires delegated permissions to create and manage Active Directory security groups and modify NTFS access control lists.

Execution should follow the principle of least privilege.
