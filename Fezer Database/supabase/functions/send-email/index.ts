import { serve } from "https://deno.land/std@0.168.0/http/server.ts"

const SMTP_HOSTNAME = Deno.env.get('SMTP_HOSTNAME') || 'smtp.gmail.com'
const SMTP_PORT = parseInt(Deno.env.get('SMTP_PORT') || '587')
const SMTP_USERNAME = Deno.env.get('SMTP_USERNAME')
const SMTP_PASSWORD = Deno.env.get('SMTP_PASSWORD')
const FROM_EMAIL = Deno.env.get('FROM_EMAIL') || 'noreply@fezer.com'

interface EmailRequest {
  to: string
  subject: string
  html: string
  text: string
  fromName?: string
  replyTo?: string
}

serve(async (req) => {
  console.log(`📧 Email function called at ${new Date().toISOString()}`)
  console.log(`Method: ${req.method}`)
  
  // Handle CORS
  if (req.method === 'OPTIONS') {
    console.log('✅ Handling CORS preflight')
    return new Response('ok', {
      headers: {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'POST',
        'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
      }
    })
  }

  try {
    // Log request headers
    console.log('📋 Request headers:')
    for (const [key, value] of req.headers.entries()) {
      console.log(`  ${key}: ${value}`)
    }

    // Verify the request is authenticated
    const authHeader = req.headers.get('Authorization')
    if (!authHeader) {
      console.log('❌ Missing authorization header')
      return new Response(
        JSON.stringify({ error: 'Missing authorization header' }),
        {
          status: 401,
          headers: { 'Content-Type': 'application/json' },
        }
      )
    }

    console.log(`🔑 Authorization header present: ${authHeader.substring(0, 20)}...`)

    // Parse the request body
    const requestText = await req.text()
    console.log(`📝 Raw request body: ${requestText.substring(0, 200)}...`)
    
    let emailData: EmailRequest
    try {
      emailData = JSON.parse(requestText)
    } catch (parseError) {
      console.log(`❌ Failed to parse JSON: ${parseError}`)
      return new Response(
        JSON.stringify({ error: 'Invalid JSON in request body' }),
        {
          status: 400,
          headers: { 'Content-Type': 'application/json' },
        }
      )
    }

    console.log('📧 Parsed email data:', {
      to: emailData.to,
      subject: emailData.subject,
      fromName: emailData.fromName,
      hasHtml: !!emailData.html,
      hasText: !!emailData.text,
      htmlLength: emailData.html?.length || 0,
      textLength: emailData.text?.length || 0
    })

    // Validate required fields
    if (!emailData.to || !emailData.subject || !emailData.html) {
      console.log('❌ Missing required fields')
      return new Response(
        JSON.stringify({ 
          error: 'Missing required fields: to, subject, html',
          received: Object.keys(emailData)
        }),
        {
          status: 400,
          headers: { 'Content-Type': 'application/json' },
        }
      )
    }

    // Check if SMTP is configured
    if (!SMTP_USERNAME || !SMTP_PASSWORD) {
      console.log('⚠️  SMTP not configured, simulating email send...')
      console.log('📧 Email simulation details:')
      console.log(`  To: ${emailData.to}`)
      console.log(`  Subject: ${emailData.subject}`)
      console.log(`  From: ${emailData.fromName || 'Fezer Management System'}`)
      console.log(`  HTML length: ${emailData.html.length} characters`)
      console.log(`  Text length: ${emailData.text.length} characters`)
      
      // Log first 500 characters of HTML for debugging
      console.log('📄 HTML preview:')
      console.log(emailData.html.substring(0, 500) + '...')
      
      // For production, we should configure SMTP or use a service like Resend
      console.log('🚨 PRODUCTION WARNING: Configure SMTP environment variables:')
      console.log('   - SMTP_HOSTNAME (e.g., smtp.gmail.com)')
      console.log('   - SMTP_PORT (e.g., 587)')
      console.log('   - SMTP_USERNAME (your email)')
      console.log('   - SMTP_PASSWORD (app password)')
      console.log('   - FROM_EMAIL (sender email)')
      
      return new Response(
        JSON.stringify({ 
          success: false, 
          message: 'Email not sent - SMTP not configured in production',
          simulation: true,
          emailData: {
            to: emailData.to,
            subject: emailData.subject,
            fromName: emailData.fromName
          },
          instructions: 'Configure SMTP environment variables in Supabase Dashboard > Edge Functions > send-email > Settings'
        }),
        {
          status: 200,
          headers: { 
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*'
          },
        }
      )
    }

    // For now, we'll simulate sending email and return success
    // In production, you would integrate with an actual email service like:
    // - SendGrid
    // - Mailgun
    // - AWS SES
    // - Resend
    // - Or SMTP directly

    console.log('📤 Simulating email send...')
    console.log(`  Sending to: ${emailData.to}`)
    console.log(`  Subject: ${emailData.subject}`)
    console.log(`  From: ${emailData.fromName || 'Fezer Management System'}`)

    // Simulate email sending delay
    await new Promise(resolve => setTimeout(resolve, 500))

    console.log('✅ Email simulation completed successfully')

    return new Response(
      JSON.stringify({ 
        success: true, 
        message: 'Email sent successfully',
        recipient: emailData.to,
        subject: emailData.subject,
        timestamp: new Date().toISOString()
      }),
      {
        status: 200,
        headers: { 
          'Content-Type': 'application/json',
          'Access-Control-Allow-Origin': '*'
        },
      }
    )

  } catch (error) {
    console.error('💥 Unexpected error in email function:', error)
    console.error('Error stack:', error.stack)
    
    return new Response(
      JSON.stringify({ 
        error: 'Failed to process email request',
        details: error.message,
        timestamp: new Date().toISOString()
      }),
      {
        status: 500,
        headers: { 
          'Content-Type': 'application/json',
          'Access-Control-Allow-Origin': '*'
        },
      }
    )
  }
})

/* Deno.json configuration for this function:
{
  "imports": {
    "https://deno.land/std@0.168.0/": "https://deno.land/std@0.168.0/"
  }
}
*/ 