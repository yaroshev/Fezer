# CoreData Model Specification

This document outlines the CoreData entities, their attributes, relationships, and validation rules for the Tool Tracking App.

## Entities

### User

Represents a user of the system (worker or admin).

**Attributes:**
- `id` (UUID, required): Unique identifier
- `name` (String, required): Full name of the user
- `pin` (String, required): PIN code for authentication (should be stored securely)
- `role` (String, required): User role ("admin" or "worker")
- `email` (String, optional): Email address
- `phone` (String, optional): Phone number
- `isActive` (Boolean, required): Whether the user account is active
- `createdAt` (Date, required): When the user was created
- `lastLoginAt` (Date, optional): Last login timestamp

**Relationships:**
- `checkouts` (to-many, CheckoutRecord): Records of tools checked out by this user
- `workSessions` (to-many, WorkSession): Work sessions logged by this user

**Validation Rules:**
- PIN must be at least 4 digits
- Role must be either "admin" or "worker"

### Tool

Represents a physical tool in the inventory.

**Attributes:**
- `id` (UUID, required): Unique identifier
- `name` (String, required): Name of the tool
- `serialNumber` (String, required): Unique serial number
- `description` (String, optional): Description of the tool
- `purchaseDate` (Date, optional): Date of purchase
- `purchasePrice` (Decimal, optional): Price of purchase
- `category` (String, optional): Tool category 
- `status` (String, required): Current status ("available", "checked-out", "maintenance", "lost")
- `condition` (String, required): Current condition ("new", "good", "fair", "poor")
- `location` (String, optional): Storage location when not checked out
- `qrCodeData` (String, required): Data encoded in the QR code
- `imageData` (Binary, optional): Image of the tool
- `createdAt` (Date, required): When the tool was added to the system
- `lastUpdatedAt` (Date, required): When the tool was last updated

**Relationships:**
- `checkoutHistory` (to-many, CheckoutRecord): History of check-outs for this tool
- `maintenanceRecords` (to-many, MaintenanceRecord): Maintenance records for this tool

**Validation Rules:**
- Serial number must be unique
- Status must be one of the predefined values
- Condition must be one of the predefined values

### CheckoutRecord

Represents a record of a tool being checked out and returned.

**Attributes:**
- `id` (UUID, required): Unique identifier
- `checkoutTime` (Date, required): When the tool was checked out
- `expectedReturnTime` (Date, optional): When the tool is expected to be returned
- `actualReturnTime` (Date, optional): When the tool was actually returned
- `checkoutCondition` (String, required): Condition at checkout
- `returnCondition` (String, optional): Condition at return
- `notes` (String, optional): Any notes about the checkout/return
- `jobsite` (String, optional): Location or job where the tool will be used
- `status` (String, required): Status of the checkout ("active", "returned", "overdue")

**Relationships:**
- `user` (to-one, User, required): User who checked out the tool
- `tool` (to-one, Tool, required): Tool that was checked out
- `returnedBy` (to-one, User, optional): User who processed the return (might be different from who checked it out)

**Validation Rules:**
- Checkout time must be before return time
- Status must be one of the predefined values

### WorkSession

Represents a work session for a user.

**Attributes:**
- `id` (UUID, required): Unique identifier
- `startTime` (Date, required): When the session started
- `endTime` (Date, optional): When the session ended
- `notes` (String, optional): Notes about the work session
- `jobsite` (String, optional): Location or job for this session

**Relationships:**
- `user` (to-one, User, required): User who logged this work session
- `toolsUsed` (to-many, Tool, optional): Tools used during this session

**Validation Rules:**
- Start time must be before end time
- A user can only have one active work session at a time

### MaintenanceRecord

Represents a maintenance event for a tool.

**Attributes:**
- `id` (UUID, required): Unique identifier
- `date` (Date, required): When the maintenance occurred
- `type` (String, required): Type of maintenance ("repair", "inspection", "calibration")
- `description` (String, required): Description of the maintenance performed
- `cost` (Decimal, optional): Cost of the maintenance
- `performedBy` (String, optional): Who performed the maintenance (could be internal or external)
- `nextMaintenanceDate` (Date, optional): When the next maintenance should occur

**Relationships:**
- `tool` (to-one, Tool, required): Tool that was maintained
- `reportedBy` (to-one, User, optional): User who reported the need for maintenance

**Validation Rules:**
- Type must be one of the predefined values

## Fetch Requests

### Common Fetch Requests

1. **Available Tools**
   - Entity: Tool
   - Predicate: status == "available"
   - Sort: name (ascending)

2. **Tools Checked Out by User**
   - Entity: CheckoutRecord
   - Predicate: user == $currentUser AND status == "active"
   - Sort: checkoutTime (descending)

3. **Overdue Tools**
   - Entity: CheckoutRecord
   - Predicate: expectedReturnTime < $now AND status == "active"
   - Sort: expectedReturnTime (ascending)

4. **User's Work Sessions**
   - Entity: WorkSession
   - Predicate: user == $currentUser
   - Sort: startTime (descending)

5. **Tool Checkout History**
   - Entity: CheckoutRecord
   - Predicate: tool == $selectedTool
   - Sort: checkoutTime (descending)

6. **Tools Needing Maintenance**
   - Entity: Tool
   - Predicate: condition == "poor" OR (maintenance.nextMaintenanceDate < $now)
   - Sort: name (ascending)

## Data Migration Strategy

As the app evolves, the data model may need to change. We'll use CoreData's lightweight migration for minor changes and manual migration for more complex changes.

### Lightweight Migration

For simple changes like:
- Adding new optional attributes
- Renaming attributes with a renaming identifier
- Adding new entities
- Making non-required relationships optional

### Manual Migration

For complex changes like:
- Changing required attributes
- Changing relationship types
- Splitting or combining entities
- Complex data transformations

## Sync Strategy with Firebase

We'll use a hybrid approach for data synchronization with Firebase:

1. **CoreData as Primary Source**: All operations first update CoreData
2. **Background Sync**: Changes are synced to Firebase in the background
3. **Conflict Resolution**: Server-wins strategy for conflicts
4. **Offline Support**: App remains fully functional offline, syncing when reconnected

### Sync Process

1. Each entity will have additional tracking attributes:
   - `isDeleted` (Boolean): For soft deletes
   - `lastSyncedAt` (Date): When the record was last synced
   - `syncStatus` (String): Status of sync ("pending", "synced", "conflict")

2. A background sync service will:
   - Push local changes to Firebase
   - Pull remote changes and update CoreData
   - Handle conflict resolution

3. Sync prioritization:
   - User changes sync immediately (when online)
   - System changes batch sync periodically
   - Large binary data (like images) sync at lower priority

## Data Security Considerations

1. **Local Encryption**: Sensitive data in CoreData will be encrypted
2. **Firebase Security Rules**: Implement strict access control in Firebase
3. **User Data**: PIN codes and credentials will use additional encryption beyond CoreData's built-in security
4. **Data Pruning**: Implement a strategy to archive or delete old records to prevent database bloat 