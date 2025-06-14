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
    const type = url.searchParams.get('type')
    
    // Get the actual frontend URL from environment variable
    const frontendUrl = Deno.env.get('FRONTEND_URL') || 'https://mfc-inc.netlify.app'
    
    if (!tokenHash || !type) {
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?error=invalid_request&error_description=Missing+token+or+type`,
        },
      })
    }

    // Get Supabase configuration
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!

    console.log('Verifying email with token_hash:', tokenHash, 'type:', type)

    // Create admin client to verify token
    const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey)

    // Verify the token directly using admin client
    const { data: verifyData, error: verifyError } = await supabaseAdmin.auth.verifyOtp({
      token_hash: tokenHash,
      type: type
    })

    if (verifyError || !verifyData.user) {
      console.error('Email verification failed:', verifyError)
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?error=verification_failed&error_description=Email+verification+failed`,
        },
      })
    }

    console.log('Email verification successful for user:', verifyData.user.email)

    // Generate session tokens for the verified user
    const { data: sessionData, error: sessionError } = await supabaseAdmin.auth.admin.generateAccessToken(
      verifyData.user.id
    )

    if (sessionError) {
      console.error('Failed to generate access token:', sessionError)
      
      // Fallback: redirect with just confirmation flag and let frontend handle password setup via edge function
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?confirmed=true&type=signup&user_id=${verifyData.user.id}`,
        },
      })
    }

    // Success with session tokens - redirect to frontend with tokens in URL fragment for security
    const tokenParams = new URLSearchParams({
      access_token: sessionData.access_token,
      token_type: 'bearer',
      expires_in: sessionData.expires_in?.toString() || '3600',
      user_id: verifyData.user.id,
      confirmed: 'true'
    })
    
    return new Response(null, {
      status: 302,
      headers: {
        'Location': `${frontendUrl}?confirmed=true&type=signup#${tokenParams.toString()}`,
      },
    })

  } catch (error) {
    console.error('Unexpected error:', error)
    const frontendUrl = Deno.env.get('FRONTEND_URL') || 'https://mfc-inc.netlify.app'
    return new Response(null, {
      status: 302,
      headers: {
        'Location': `${frontendUrl}?error=server_error&error_description=An+unexpected+error+occurred`,
      },
    })
  }
}) 