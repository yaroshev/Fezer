import React from 'react';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import LoginScreen from './LoginScreen';
import SessionRestorationScreen from './SessionRestorationScreen';
import WelcomeScreen from './WelcomeScreen';
import { useAuth } from '../hooks/useAuth';
import { UserRole } from '../types/User';

// Placeholder components for different user types
const AdminView: React.FC = () => <WelcomeScreen message="Welcome Admin!" />;
const ClientView: React.FC = () => <WelcomeScreen message="Welcome Client!" />;
const EmployeeView: React.FC = () => <WelcomeScreen message="Welcome Employee!" />;

const App: React.FC = () => {
  const { currentUser, isAuthenticated, isRestoringSession } = useAuth();

  // Show loading screen while checking for existing session
  if (isRestoringSession) {
    return (
      <SafeAreaProvider>
        <SessionRestorationScreen />
      </SafeAreaProvider>
    );
  }

  // Show appropriate view based on authentication state
  if (isAuthenticated && currentUser) {
    // Route to user view based on role
    const UserView = () => {
      switch (currentUser.role) {
        case UserRole.ADMIN:
          return <AdminView />;
        case UserRole.CLIENT:
          return <ClientView />;
        case UserRole.EMPLOYEE:
          return <EmployeeView />;
        default:
          return <WelcomeScreen message="Error: Unknown user role" />;
      }
    };

    return (
      <SafeAreaProvider>
        <UserView />
      </SafeAreaProvider>
    );
  }

  // Show welcome/login screen
  return (
    <SafeAreaProvider>
      <WelcomeScreen />
    </SafeAreaProvider>
  );
};

export default App; 