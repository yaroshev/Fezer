# Firebase Integration Plan

This document outlines the approach for integrating Firebase services into the Tool Tracking App.

## Firebase Services to Utilize

### 1. Firebase Authentication
- Used for user authentication and management
- Supports PIN-based authentication via custom authentication
- Will store user accounts and roles

### 2. Cloud Firestore
- NoSQL database for storing application data
- Will mirror CoreData structure for cloud synchronization
- Enables real-time updates across multiple devices

### 3. Firebase Storage
- For storing tool images and other binary assets
- Provides efficient storage and retrieval of media files

### 4. Firebase Cloud Functions
- Backend logic for complex operations
- Data validation and security enforcement
- Background processing tasks

### 5. Firebase Cloud Messaging
- Push notifications for important events
- Alerts for overdue tools
- Administrative notifications

## Database Structure

### Users Collection
```
users/
  {userId}/
    uid: String
    name: String
    email: String (optional)
    phone: String (optional)
    role: String ("admin" or "worker")
    pin: String (hashed)
    isActive: Boolean
    createdAt: Timestamp
    lastLoginAt: Timestamp
    fcmToken: String (for push notifications)
```

### Tools Collection
```
tools/
  {toolId}/
    id: String
    name: String
    serialNumber: String
    description: String
    purchaseDate: Timestamp
    purchasePrice: Number
    category: String
    status: String
    condition: String
    location: String
    imageUrl: String (reference to Storage)
    qrCodeData: String
    createdAt: Timestamp
    lastUpdatedAt: Timestamp
```

### Checkout Records Collection
```
checkoutRecords/
  {recordId}/
    id: String
    toolId: String (reference to tool)
    userId: String (reference to user)
    checkoutTime: Timestamp
    expectedReturnTime: Timestamp
    actualReturnTime: Timestamp (optional)
    checkoutCondition: String
    returnCondition: String (optional)
    notes: String
    jobsite: String
    status: String
    returnedById: String (optional)
```

### Work Sessions Collection
```
workSessions/
  {sessionId}/
    id: String
    userId: String (reference to user)
    startTime: Timestamp
    endTime: Timestamp (optional)
    notes: String
    jobsite: String
    toolsUsed: Array<String> (references to tools)
```

### Maintenance Records Collection
```
maintenanceRecords/
  {recordId}/
    id: String
    toolId: String (reference to tool)
    date: Timestamp
    type: String
    description: String
    cost: Number
    performedBy: String
    nextMaintenanceDate: Timestamp
    reportedById: String (optional)
```

## Security Rules

### Basic Structure
```
service cloud.firestore {
  match /databases/{database}/documents {
    // User authentication check
    function isAuthenticated() {
      return request.auth != null;
    }
    
    // Admin role check
    function isAdmin() {
      return isAuthenticated() && 
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == "admin";
    }
    
    // Check if user is accessing their own data
    function isSelf(userId) {
      return isAuthenticated() && request.auth.uid == userId;
    }
    
    // User collection rules
    match /users/{userId} {
      allow read: if isAuthenticated();
      allow create, update: if isAdmin() || isSelf(userId);
      allow delete: if isAdmin();
    }
    
    // Tool collection rules
    match /tools/{toolId} {
      allow read: if isAuthenticated();
      allow create, update, delete: if isAdmin();
    }
    
    // Checkout record rules
    match /checkoutRecords/{recordId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update: if isAuthenticated() && 
        (resource.data.userId == request.auth.uid || isAdmin());
      allow delete: if isAdmin();
    }
    
    // Work session rules
    match /workSessions/{sessionId} {
      allow read: if isAuthenticated() && 
        (resource.data.userId == request.auth.uid || isAdmin());
      allow create, update: if isAuthenticated() && 
        (request.resource.data.userId == request.auth.uid || isAdmin());
      allow delete: if isAdmin();
    }
    
    // Maintenance record rules
    match /maintenanceRecords/{recordId} {
      allow read: if isAuthenticated();
      allow create, update, delete: if isAdmin();
    }
  }
}
```

## Authentication Strategy

### Custom Authentication for PIN
1. Create a Firebase Cloud Function for PIN authentication
2. Client sends PIN to the function
3. Function verifies PIN against stored hash
4. If valid, function creates a custom token
5. Client uses custom token to authenticate with Firebase

### User Creation Process
1. Admins can create new user accounts through the app
2. Initial PIN is set during user creation
3. User can change PIN after first login
4. Option to add email/phone for account recovery

## Data Synchronization Strategy

### CoreData to Firebase Sync
1. Local changes create a "pending" sync record
2. Background service periodically processes pending syncs
3. Changes are pushed to Firebase in batches
4. Conflict resolution follows "server wins" strategy

### Firebase to CoreData Sync
1. App subscribes to relevant collections
2. Real-time updates trigger CoreData updates
3. Changes are applied within a persistent store transaction
4. Local cache is maintained for offline access

### Sync Status Tracking
Each entity includes:
- `syncStatus`: "pending", "synced", "conflict"
- `lastSyncedAt`: Timestamp of last successful sync
- `isDeleted`: Soft delete flag for sync purposes

## Offline Capabilities

### Offline-First Approach
1. App functions fully offline using CoreData
2. All CRUD operations work without network connection
3. Changes are queued for syncing when connection is restored

### Sync Priority
1. Critical data (user authentication, active checkouts) sync first
2. Large binary data (images) sync at lower priority
3. Historical data syncs with lowest priority

## Cloud Functions

### Functions to Implement

1. **PIN Authentication**
   - Input: PIN code, device identifier
   - Output: Custom token or error

2. **QR Code Generation**
   - Input: Tool ID and metadata
   - Output: QR code image URL and data

3. **Checkout Notification**
   - Trigger: New checkout record
   - Action: Notify relevant users

4. **Return Reminder**
   - Trigger: Scheduled function checking for overdue tools
   - Action: Send push notification to user

5. **Data Aggregation**
   - Trigger: On-demand or scheduled
   - Action: Generate usage reports and statistics

6. **User Account Management**
   - Input: User data
   - Output: Created/updated user with secure PIN storage

## Firebase Storage

### Storage Structure
```
/tool-images/{toolId}/{timestamp}.jpg
/qr-codes/{toolId}.png
/exports/{userId}/{reportId}.csv
```

### Storage Rules
```
service firebase.storage {
  match /b/{bucket}/o {
    function isAuthenticated() {
      return request.auth != null;
    }
    
    function isAdmin() {
      return isAuthenticated() && 
        firestore.get(/databases/(default)/documents/users/$(request.auth.uid)).data.role == "admin";
    }
    
    // Tool images
    match /tool-images/{toolId}/{fileName} {
      allow read: if isAuthenticated();
      allow write: if isAdmin();
    }
    
    // QR codes
    match /qr-codes/{toolId}.png {
      allow read: if isAuthenticated();
      allow write: if isAdmin();
    }
    
    // Export files
    match /exports/{userId}/{fileName} {
      allow read: if isAuthenticated() && (request.auth.uid == userId || isAdmin());
      allow write: if isAdmin();
    }
  }
}
```

## Implementation Approach

### Phase 1: Authentication & Basic Structure
1. Set up Firebase project
2. Implement authentication service
3. Create basic Firestore collections
4. Set up security rules

### Phase 2: CoreData Integration
1. Implement data models in CoreData
2. Create sync service framework
3. Implement basic CRUD operations with sync

### Phase 3: Storage & Advanced Features
1. Set up Firebase Storage for images
2. Implement QR code generation and storage
3. Create Cloud Functions for notifications

### Phase 4: Offline Capability & Robustness
1. Implement robust offline support
2. Add conflict resolution
3. Create background sync services

### Phase 5: Analytics & Monitoring
1. Add Firebase Analytics
2. Implement crash reporting
3. Set up performance monitoring

## Dependencies

1. **Firebase iOS SDK**
   - FirebaseAuth
   - FirebaseFirestore
   - FirebaseStorage
   - FirebaseFunctions
   - FirebaseMessaging

2. **Additional Packages**
   - CryptoKit (for secure PIN handling)
   - CoreImage (for QR processing)

## Security Considerations

1. **Data Encryption**
   - All sensitive data encrypted at rest
   - Secure PIN storage using industry standards

2. **Authentication Security**
   - PIN attempt throttling
   - Device verification
   - Session expiration policies

3. **Backup Strategy**
   - Regular Firestore exports
   - Data retention policies
   - Disaster recovery plan

4. **Compliance**
   - Ensure GDPR compliance for user data
   - Implement data privacy controls
   - Create data deletion capabilities

## Performance Optimization

1. **Query Optimization**
   - Use appropriate indexes
   - Implement pagination for large data sets
   - Denormalize data where appropriate

2. **Offline Performance**
   - Prioritize critical data for offline access
   - Implement efficient local caching
   - Optimize binary asset storage

3. **Network Usage**
   - Batch updates to reduce network calls
   - Compress data where possible
   - Implement retry mechanisms with exponential backoff 