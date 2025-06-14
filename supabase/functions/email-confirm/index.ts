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
    
    console.log('Email confirmation request:', { tokenHash, type, frontendUrl })
    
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

    // Create client with anon key (not service key) for email verification
    const supabaseClient = createClient(supabaseUrl, supabaseAnonKey)

    // Try to verify the email confirmation token
    console.log('Attempting to verify OTP with token_hash:', tokenHash.substring(0, 20) + '...')
    
    const { data: verifyData, error: verifyError } = await supabaseClient.auth.verifyOtp({
      token_hash: tokenHash,
      type: 'email'  // Force email type regardless of URL parameter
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

    // Check if we got access tokens from the verification
    if (verifyData.session?.access_token) {
      console.log('Got session tokens from verification, redirecting with tokens')
      // Success with session tokens - redirect to frontend with tokens in URL fragment for security
      const tokenParams = new URLSearchParams({
        access_token: verifyData.session.access_token,
        refresh_token: verifyData.session.refresh_token || '',
        token_type: 'bearer',
        expires_in: '3600',
        confirmed: 'true'
      })
      
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?confirmed=true&type=signup#${tokenParams.toString()}`,
        },
      })
    } else {
      console.log('No session tokens from verification, redirecting with user_id for fallback')
      // Success but no tokens - redirect with user_id for edge function fallback
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?confirmed=true&type=signup&user_id=${verifyData.user.id}`,
        },
      })
    }

  } catch (error) {
    console.error('Unexpected error in email-confirm:', error)
    const frontendUrl = Deno.env.get('FRONTEND_URL') || 'https://mfc-inc.netlify.app'
    return new Response(null, {
      status: 302,
      headers: {
        'Location': `${frontendUrl}?error=server_error&error_description=An+unexpected+error+occurred`,
      },
    })
  }
}) 