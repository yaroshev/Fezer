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

    // Initialize Supabase client
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!
    const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
    const supabase = createClient(supabaseUrl, supabaseServiceKey, {
      auth: {
        autoRefreshToken: false,
        persistSession: false
      }
    })

    console.log('Verifying email with token_hash:', tokenHash, 'type:', type)

    // Verify the email using the token hash
    const { data, error } = await supabase.auth.verifyOtp({
      token_hash: tokenHash,
      type: 'email'
    })

    if (error) {
      console.error('Email verification failed:', error)
      return new Response(null, {
        status: 302,
        headers: {
          'Location': `${frontendUrl}?error=verification_failed&error_description=${encodeURIComponent(error.message)}`,
        },
      })
    }

    console.log('Email verification successful:', data)

    // Success - redirect to frontend with success parameters
    return new Response(null, {
      status: 302,
      headers: {
        'Location': `${frontendUrl}?confirmed=true&type=signup`,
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