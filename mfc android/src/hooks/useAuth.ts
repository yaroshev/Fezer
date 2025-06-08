import { useState, useEffect, useCallback } from 'react';
import { User } from '../types/User';
import { AuthError, getAuthErrorMessage } from '../types/Auth';
import SupabaseService from '../services/SupabaseService';

interface UseAuthReturn {
  currentUser: User | null;
  isAuthenticated: boolean;
  isLoading: boolean;
  isRestoringSession: boolean;
  error: string | null;
  signIn: (email: string, password: string) => Promise<void>;
  signOut: () => Promise<void>;
  refreshSession: () => Promise<void>;
  clearError: () => void;
}

export const useAuth = (): UseAuthReturn => {
  const [currentUser, setCurrentUser] = useState<User | null>(null);
  const [isAuthenticated, setIsAuthenticated] = useState<boolean>(false);
  const [isLoading, setIsLoading] = useState<boolean>(false);
  const [isRestoringSession, setIsRestoringSession] = useState<boolean>(true);
  const [error, setError] = useState<string | null>(null);

  const supabase = SupabaseService.getInstance();

  // Clear auth state helper
  const clearAuthState = useCallback(() => {
    setCurrentUser(null);
    setIsAuthenticated(false);
    setError(null);
  }, []);

  // Session restoration
  const restoreSession = useCallback(async () => {
    console.log('useAuth: Attempting to restore session...');
    setIsRestoringSession(true);
    setError(null);

    try {
      // Check if there's an existing session
      const session = await supabase.getCurrentSession();
      
      if (session && session.user) {
        console.log('useAuth: Found existing session, attempting to restore user data...');
        
        const userId = session.user.id;
        console.log(`useAuth: Session user ID: ${userId}`);
        
        // Fetch user data from database
        const user = await supabase.fetchUserById(userId);
        
        // Restore authentication state
        setCurrentUser(user);
        setIsAuthenticated(true);
        
        console.log(`useAuth: Session restored successfully for user: ${user.email}`);
      } else {
        console.log('useAuth: No existing session found');
        clearAuthState();
      }
    } catch (error) {
      console.log(`useAuth: Session restoration failed: ${error}`);
      clearAuthState();
    }

    setIsRestoringSession(false);
    console.log('useAuth: Session restoration completed');
  }, [supabase, clearAuthState]);

  // Sign in function
  const signIn = useCallback(async (email: string, password: string) => {
    console.log(`useAuth: Starting sign-in for ${email}`);
    setIsLoading(true);
    setError(null);

    try {
      console.log('useAuth: Calling SupabaseService.signIn');
      const user = await supabase.signIn(email, password);
      console.log(`useAuth: Successfully signed in user with role: ${user.role}`);
      
      setCurrentUser(user);
      setIsAuthenticated(true);
    } catch (error: any) {
      console.log(`useAuth: Auth error during sign-in: ${error}`);
      
      // Handle different error types
      if (error.message?.includes('Invalid login credentials')) {
        setError(getAuthErrorMessage(AuthError.INVALID_CREDENTIALS));
      } else if (error.message?.includes('network')) {
        setError(getAuthErrorMessage(AuthError.NETWORK_ERROR));
      } else {
        setError(getAuthErrorMessage(AuthError.INVALID_CREDENTIALS));
      }
      
      clearAuthState();
    }

    setIsLoading(false);
    console.log(`useAuth: Sign-in process completed, isAuthenticated: ${isAuthenticated}`);
  }, [supabase, clearAuthState, isAuthenticated]);

  // Sign out function
  const signOut = useCallback(async () => {
    setIsLoading(true);
    setError(null);

    try {
      await supabase.signOut();
      clearAuthState();
      console.log('useAuth: Successfully signed out');
    } catch (error: any) {
      console.log(`useAuth: Sign out error: ${error}`);
      setError(getAuthErrorMessage(AuthError.INVALID_SESSION));
    }

    setIsLoading(false);
  }, [supabase, clearAuthState]);

  // Manual session refresh
  const refreshSession = useCallback(async () => {
    console.log('useAuth: Manually refreshing session...');
    await restoreSession();
  }, [restoreSession]);

  // Clear error function
  const clearError = useCallback(() => {
    setError(null);
  }, []);

  // Effect to restore session on mount
  useEffect(() => {
    restoreSession();
  }, [restoreSession]);

  return {
    currentUser,
    isAuthenticated,
    isLoading,
    isRestoringSession,
    error,
    signIn,
    signOut,
    refreshSession,
    clearError
  };
}; 