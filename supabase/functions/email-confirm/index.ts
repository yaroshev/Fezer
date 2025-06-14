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
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY')!

    console.log('Verifying email with token_hash:', tokenHash, 'type:', type)

    // Make direct HTTP request to Supabase auth verify endpoint
    const verifyResponse = await fetch(`${supabaseUrl}/auth/v1/verify`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'apikey': supabaseAnonKey,
        'Authorization': `Bearer ${supabaseAnonKey}`
      },
      body: JSON.stringify({
        token_hash: tokenHash,
        type: 'email'
      })
    })

    if (!verifyResponse.ok) {
      const errorData = await verifyResponse.text()
      console.error('Email verification failed:', verifyResponse.status, errorData)
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?error=verification_failed&error_description=Email+verification+failed`,
        },
      })
    }

    const verifyData = await verifyResponse.json()
    console.log('Email verification successful:', verifyData)

    // Check if verification data contains tokens
    if (verifyData.access_token && verifyData.refresh_token) {
      // Success with tokens - redirect to frontend with tokens in hash for security
      const tokenParams = new URLSearchParams({
        access_token: verifyData.access_token,
        refresh_token: verifyData.refresh_token,
        token_type: verifyData.token_type || 'bearer',
        expires_in: verifyData.expires_in?.toString() || '3600'
      })
      
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?confirmed=true&type=signup#${tokenParams.toString()}`,
        },
      })
    } else {
      // Success without tokens - redirect with basic confirmation
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?confirmed=true&type=signup`,
        },
      })
    }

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