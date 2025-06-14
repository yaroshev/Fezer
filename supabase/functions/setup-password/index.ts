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

    const { access_token, refresh_token, password, code } = await req.json()

    if ((!access_token || !refresh_token) && !code) {
      return new Response(
        JSON.stringify({ error: 'Missing required fields: either (access_token, refresh_token) or code, plus password' }),
        { 
          status: 400, 
          headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
        }
      )
    }

    if (!password) {
      return new Response(
        JSON.stringify({ error: 'Password is required' }),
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

    console.log('Setting up password for user session')

    // Create admin client with service role key
    const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey)

    let userId: string;

    // Handle different auth methods
    if (code) {
      // Method 1: Exchange code for session using regular client (not admin)
      // PKCE codes can only be exchanged by the same client that initiated the flow
      console.log('Exchanging code for session...')
      const supabaseClient = createClient(supabaseUrl, Deno.env.get('SUPABASE_ANON_KEY')!)
      const { data: codeData, error: codeError } = await supabaseClient.auth.exchangeCodeForSession(code)
      
      if (codeError || !codeData.user) {
        console.error('Failed to exchange code:', codeError)
        return new Response(
          JSON.stringify({ error: 'Invalid or expired confirmation code' }),
          { 
            status: 401, 
            headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
          }
        )
      }
      
      userId = codeData.user.id
      console.log('Code exchange successful for user:', userId)
      
    } else {
      // Method 2: Use provided tokens
      console.log('Using provided tokens...')
      const { data: sessionData, error: sessionError } = await supabaseAdmin.auth.setSession({
        access_token,
        refresh_token
      })

      if (sessionError || !sessionData.user) {
        console.error('Failed to establish session:', sessionError)
        return new Response(
          JSON.stringify({ error: 'Invalid session tokens' }),
          { 
            status: 401, 
            headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
          }
        )
      }

      userId = sessionData.user.id
      console.log('Session established for user:', userId)
    }

    // Update the user's password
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

    // Get user data for response
    const { data: userData, error: userError } = await supabaseAdmin.auth.admin.getUserById(userId)
    
    if (!userError && userData.user) {
      // Also update the user record in the public.users table if it exists
      try {
        const { error: dbUpdateError } = await supabaseAdmin
          .from('users')
          .update({ 
            status: 'active',
            updated_at: new Date().toISOString()
          })
          .eq('email', userData.user.email)

        if (dbUpdateError) {
          console.warn('Failed to update user status in public.users table:', dbUpdateError)
          // Don't fail the request for this, as the main password update succeeded
        }
      } catch (err) {
        console.warn('Error updating public.users table:', err)
      }
    }

    return new Response(
      JSON.stringify({ 
        success: true, 
        message: 'Password set up successfully',
        user: {
          id: userId,
          email: userData?.user?.email || 'unknown'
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
      JSON.stringify({ error: 'Internal server error' }),
      { 
        status: 500, 
        headers: { ...corsHeaders, 'Content-Type': 'application/json' } 
      }
    )
  }
}) 