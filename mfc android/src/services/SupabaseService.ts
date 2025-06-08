import { createClient, SupabaseClient, Session } from '@supabase/supabase-js';
import { User, UserRole, UserResponseWithNames } from '../types/User';
import { AuthError } from '../types/Auth';

class SupabaseService {
  private static instance: SupabaseService;
  private client: SupabaseClient;

  private constructor() {
    // Supabase configuration
    const supabaseURL = 'https://bpnwodgubpmhhkpoygip.supabase.co';
    const supabaseKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJwbndvZGd1YnBtaGhrcG95Z2lwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDcyNjc4NDgsImV4cCI6MjA2Mjg0Mzg0OH0.5Qobz9DDYdZifml0saDu8aEMgXwTP8sAczotl1JrKpQ';

    this.client = createClient(supabaseURL, supabaseKey);
  }

  public static getInstance(): SupabaseService {
    if (!SupabaseService.instance) {
      SupabaseService.instance = new SupabaseService();
    }
    return SupabaseService.instance;
  }

  // Public getter for other services to access the client
  public get supabaseClient(): SupabaseClient {
    return this.client;
  }

  // MARK: - Authentication

  public async signIn(email: string, password: string): Promise<User> {
    console.log(`SupabaseService: Attempting to sign in with email: ${email}`);
    
    try {
      const { data: authResponse, error: authError } = await this.client.auth.signInWithPassword({
        email,
        password
      });

      if (authError) {
        console.log(`SupabaseService: Sign-in error: ${authError.message}`);
        throw authError;
      }

      if (!authResponse.user) {
        throw new Error('No user returned from authentication');
      }

      console.log(`SupabaseService: Auth successful, got user ID: ${authResponse.user.id}`);
      const userId = authResponse.user.id;

      console.log(`SupabaseService: Fetching user role for ID: ${userId}`);
      const user = await this.fetchUserRole(userId);
      console.log(`SupabaseService: Successfully fetched user with role: ${user.role}`);
      
      return user;
    } catch (error) {
      console.log(`SupabaseService: Sign-in error: ${error}`);
      throw error;
    }
  }

  public async signOut(): Promise<void> {
    const { error } = await this.client.auth.signOut();
    if (error) {
      throw error;
    }
  }

  // MARK: - User Data

  public async fetchUserById(userId: string): Promise<User> {
    console.log(`SupabaseService: Fetching user by ID: ${userId}`);
    return await this.fetchUserRole(userId);
  }

  private async fetchUserRole(userId: string): Promise<User> {
    console.log(`SupabaseService: Building query for user ID: ${userId}`);
    
    try {
      const { data, error } = await this.client
        .from('users')
        .select('id, email, first_name, last_name, role')
        .eq('id', userId)
        .single();

      if (error) {
        console.log(`SupabaseService: Error in fetchUserRole: ${error.message}`);
        throw error;
      }

      console.log(`SupabaseService: Got response with data: ${JSON.stringify(data)}`);

      if (!data) {
        console.log('SupabaseService: No data returned from query');
        throw new Error(AuthError.USER_NOT_FOUND);
      }

      // Try to decode with the new structure including names
      const userResponse = data as UserResponseWithNames;
      
      const user: User = {
        id: userResponse.id,
        email: userResponse.email,
        firstName: userResponse.first_name || undefined,
        lastName: userResponse.last_name || undefined,
        role: (userResponse.role as UserRole) || UserRole.EMPLOYEE
      };

      console.log(`SupabaseService: Successfully decoded user: ${user.email} with role: ${user.role}`);
      return user;
    } catch (error) {
      console.log(`SupabaseService: Error in fetchUserRole: ${error}`);
      throw error;
    }
  }

  // MARK: - Session Management

  public async getCurrentSession(): Promise<Session | null> {
    const { data: { session }, error } = await this.client.auth.getSession();
    
    if (error) {
      console.log(`SupabaseService: Error getting session: ${error.message}`);
      throw error;
    }
    
    return session;
  }

  public async refreshSession(): Promise<void> {
    const { error } = await this.client.auth.refreshSession();
    
    if (error) {
      console.log(`SupabaseService: Error refreshing session: ${error.message}`);
      throw error;
    }
  }

  public async hasValidSession(): Promise<boolean> {
    try {
      const session = await this.getCurrentSession();
      return session !== null;
    } catch (error) {
      console.log(`SupabaseService: Error checking session validity: ${error}`);
      return false;
    }
  }
}

export default SupabaseService; 