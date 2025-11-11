import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

Deno.serve(async (req) => {
  // Handle CORS preflight requests
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    // Only allow POST requests
    if (req.method !== 'POST') {
      return new Response(
        JSON.stringify({ error: 'Method not allowed' }),
        { 
          status: 405, 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
        }
      )
    }

    const { access_token, refresh_token, password, code, user_id, token_hash, type: otp_type } = await req.json()

    if (!password) {
      return new Response(
        JSON.stringify({ error: 'Password is required' }),
        { 
          status: 400, 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
        }
      )
    }

    if ((!access_token || !refresh_token) && !code && !user_id && !token_hash) {
      return new Response(
        JSON.stringify({ error: 'Missing required authentication: either (access_token, refresh_token), code, or user_id' }),
        { 
          status: 400, 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
        }
      )
    }

    // Validate password requirements
    if (password.length < 8 || 
        !/[a-z]/.test(password) || 
        !/[A-Z]/.test(password) || 
        !/[0-9]/.test(password)) {
      return new Response(
        JSON.stringify({ 
          error: 'Password must be at least 8 characters long and include uppercase, lowercase, and numbers' 
        }),
        { 
          status: 400, 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
        }
      )
    }

    // Get Supabase configuration
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY')!

    console.log('Setting up password for user session')

    // Create admin client with service role key
    const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey)
    
    let userId: string;
    let userEmail: string;

    // Handle different auth methods
    if (user_id) {
      // Method 1: Direct user_id from email confirmation
      console.log('Using provided user_id from email confirmation...');
      userId = user_id;
      
      // Get user details from admin client
      try {
        const { data: userData, error: userError } = await supabaseAdmin.auth.admin.getUserById(userId);
        if (userError || !userData.user) {
          return new Response(
            JSON.stringify({ error: 'Invalid user_id: ' + (userError?.message || 'User not found') }),
            { 
              status: 401, 
              headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
            }
          )
        }
        userEmail = userData.user.email || 'unknown';
        console.log('User found via user_id:', userId, userEmail);
      } catch (err) {
        console.error('Error fetching user by ID:', err);
        return new Response(
          JSON.stringify({ error: 'Failed to fetch user details' }),
          { 
            status: 500, 
            headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
          }
        )
      }
      
    } else if (token_hash) {
      // Method 1b: Recovery flow using token hash (from email reset link)
      console.log('Verifying recovery token...')
      
      const supabaseClient = createClient(supabaseUrl, supabaseAnonKey)
      
      try {
        const { data: verifyData, error: verifyError } = await supabaseClient.auth.verifyOtp({
          token_hash: token_hash,
          type: (otp_type as 'recovery' | 'email' | 'magiclink' | 'signup') || 'recovery'
        })
        
        if (verifyError) {
          console.error('Recovery token verification failed:', verifyError)
          return new Response(
            JSON.stringify({ error: 'Invalid or expired recovery token: ' + verifyError.message }),
            { 
              status: 401, 
              headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
            }
          )
        }
        
        if (!verifyData.user) {
          return new Response(
            JSON.stringify({ error: 'No user data returned from recovery verification' }),
            { 
              status: 401, 
              headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
            }
          )
        }
        
        userId = verifyData.user.id
        userEmail = verifyData.user.email || 'unknown'
        console.log('Recovery verification successful for user:', userId, userEmail)
        
      } catch (err) {
        console.error('Recovery verifyOtp error:', err)
        return new Response(
          JSON.stringify({ error: 'Failed to process recovery token' }),
          { 
            status: 500, 
            headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
          }
        )
      }
      
    } else if (code) {
      // Method 1: PKCE code exchange
      // For PKCE, we need to use a client with anon key, not service key
      console.log('Exchanging PKCE code for session...')
      
      const supabaseClient = createClient(supabaseUrl, supabaseAnonKey)
      
      try {
        const { data, error: codeError } = await supabaseClient.auth.exchangeCodeForSession(code)
        
        if (codeError) {
          console.error('PKCE code exchange failed:', codeError)
          return new Response(
            JSON.stringify({ error: 'Invalid or expired confirmation code: ' + codeError.message }),
            { 
              status: 401, 
              headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
            }
          )
        }
        
        if (!data.user) {
          return new Response(
            JSON.stringify({ error: 'No user data returned from code exchange' }),
            { 
              status: 401, 
              headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
            }
          )
        }
        
        userId = data.user.id
        userEmail = data.user.email || 'unknown'
        console.log('PKCE code exchange successful for user:', userId, userEmail)
        
      } catch (err) {
        console.error('PKCE code exchange error:', err)
        return new Response(
          JSON.stringify({ error: 'Failed to process confirmation code' }),
          { 
            status: 500, 
            headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
          }
        )
      }
      
    } else {
      // Method 2: Use provided tokens with admin client
      console.log('Using provided tokens...')
      
      try {
        const { data: sessionData, error: sessionError } = await supabaseAdmin.auth.setSession({
          access_token,
          refresh_token
        })

        if (sessionError) {
          console.error('Failed to establish session:', sessionError)
          return new Response(
            JSON.stringify({ error: 'Invalid session tokens: ' + sessionError.message }),
            { 
              status: 401, 
              headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
            }
          )
        }

        if (!sessionData.user) {
          return new Response(
            JSON.stringify({ error: 'No user data in session' }),
            { 
              status: 401, 
              headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
            }
          )
        }

        userId = sessionData.user.id
        userEmail = sessionData.user.email || 'unknown'
        console.log('Session established for user:', userId, userEmail)
        
      } catch (err) {
        console.error('Session establishment error:', err)
        return new Response(
          JSON.stringify({ error: 'Failed to establish session' }),
          { 
            status: 500, 
            headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
          }
        )
      }
    }

    // Update the user's password using admin client
    try {
      console.log('Updating password for user:', userId)
      
      const { error: updateError } = await supabaseAdmin.auth.admin.updateUserById(
        userId,
        { password }
      )

      if (updateError) {
        console.error('Failed to update password:', updateError)
        return new Response(
          JSON.stringify({ error: 'Failed to update password: ' + updateError.message }),
          { 
            status: 500, 
            headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
          }
        )
      }

      console.log('Password updated successfully for user:', userId)

    } catch (err) {
      console.error('Password update error:', err)
      return new Response(
        JSON.stringify({ error: 'Failed to update password' }),
        { 
          status: 500, 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
        }
      )
    }

    // Update user status in public.users table if it exists
    try {
      const { error: dbUpdateError } = await supabaseAdmin
        .from('users')
        .update({ 
          status: 'active',
          updated_at: new Date().toISOString()
        })
        .eq('id', userId)

      if (dbUpdateError) {
        console.warn('Failed to update user status in public.users table:', dbUpdateError)
        // Don't fail the request for this, as the main password update succeeded
      } else {
        console.log('Updated user status to active in public.users table')
      }
    } catch (err) {
      console.warn('Error updating public.users table:', err)
    }

    return new Response(
      JSON.stringify({ 
        success: true, 
        message: 'Password set up successfully',
        user: {
          id: userId,
          email: userEmail
        }
      }),
      { 
        status: 200, 
        headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
      }
    )

  } catch (error) {
    console.error('Unexpected error:', error)
    return new Response(
      JSON.stringify({ error: 'Internal server error: ' + error.message }),
      { 
        status: 500, 
        headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
      }
    )
  }
}) 