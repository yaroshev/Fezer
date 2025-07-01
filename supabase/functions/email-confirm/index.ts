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
    const url = new URL(req.url)
    const tokenHash = url.searchParams.get('token_hash')
    const type = url.searchParams.get('type') || 'signup'
    
    // Get the actual frontend URL from environment variable
    const frontendUrl = Deno.env.get('FRONTEND_URL') || 'https://mfc-inc.netlify.app'
    
    console.log('Email confirmation request:', { tokenHash: tokenHash?.substring(0, 20) + '...', type, frontendUrl })
    
    if (!tokenHash) {
      console.log('Missing token_hash, redirecting to error page')
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?error=invalid_request&error_description=Missing+confirmation+token`,
        },
      })
    }

    // Get Supabase configuration
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY')!

    console.log('Creating client with anon key for verification')

    // Create client with anon key for email verification
    const supabaseClient = createClient(supabaseUrl, supabaseAnonKey)

    // Try to verify the email confirmation token
    console.log('Attempting to verify OTP with token_hash')
    
    const { data: verifyData, error: verifyError } = await supabaseClient.auth.verifyOtp({
      token_hash: tokenHash,
      type: 'email'
    })

    if (verifyError) {
      console.error('Email verification failed:', verifyError)
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?error=verification_failed&error_description=${encodeURIComponent(verifyError.message)}`,
        },
      })
    }

    if (!verifyData.user) {
      console.error('No user data returned from verification')
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?error=verification_failed&error_description=No+user+data+returned`,
        },
      })
    }

    console.log('Email verification successful for user:', verifyData.user.email)

    // Success - redirect with user_id for password setup
    return new Response(null, {
      status: 302,
      headers: {
        'Location': `${frontendUrl}?confirmed=true&type=signup&user_id=${verifyData.user.id}`,
      },
    })

  } catch (error) {
    console.error('Error in email confirmation:', error)
    const frontendUrl = Deno.env.get('FRONTEND_URL') || 'https://mfc-inc.netlify.app'
    return new Response(null, {
      status: 302,
      headers: {
        'Location': `${frontendUrl}?error=server_error&error_description=${encodeURIComponent(error.message)}`,
      },
    })
  }
}) 