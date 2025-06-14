const { createClient } = require('@supabase/supabase-js');

// Test the complete email confirmation flow
async function testEmailFlow() {
  console.log('=== Testing Complete Email Confirmation Flow ===\n');
  
  // Use local Supabase for testing
  const supabaseAdmin = createClient(
    'http://127.0.0.1:54321',
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImV4cCI6MTk4MzgxMjk5Nn0.EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU'
  );
  
  try {
    // Step 1: Create a user (simulating admin approval)
    console.log('1. Creating user (simulating admin approval)...');
    const testEmail = `test-flow-${Date.now()}@example.com`;
    
    const { data: createData, error: createError } = await supabaseAdmin.auth.admin.createUser({
      email: testEmail,
      email_confirm: false, // This should trigger confirmation email
      user_metadata: {
        name: 'Test User',
        role: 'worker'
      }
    });
    
    if (createError) {
      console.error('Error creating user:', createError);
      return;
    }
    
    console.log('✅ User created:', createData.user.email);
    console.log('   Email confirmed:', !!createData.user.email_confirmed_at);
    console.log('   User ID:', createData.user.id);
    
    // Step 2: Manually trigger email confirmation (what the send-email function would do)
    console.log('\n2. Triggering email confirmation...');
    
    // In production, this would be done by the send-email function
    // For testing, we'll manually call the auth API to send confirmation
    const { error: inviteError } = await supabaseAdmin.auth.admin.inviteUserByEmail(testEmail);
    
    if (inviteError) {
      console.error('Error sending invite:', inviteError);
    } else {
      console.log('✅ Confirmation email would be sent to:', testEmail);
    }
    
    // Step 3: Simulate clicking the email confirmation link
    console.log('\n3. Simulating email confirmation click...');
    
    // Since we can't get the actual token from the email, let's test our edge function structure
    console.log('   Testing email-confirm edge function endpoint...');
    
    const testResponse = await fetch('http://127.0.0.1:54321/functions/v1/email-confirm?token_hash=test&type=signup', {
      method: 'GET',
      headers: {
        'Authorization': 'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0'
      }
    });
    
    console.log('   Edge function response status:', testResponse.status);
    console.log('   Response headers:', Object.fromEntries(testResponse.headers.entries()));
    
    // Step 4: Test password setup edge function
    console.log('\n4. Testing password setup edge function...');
    
    const passwordResponse = await fetch('http://127.0.0.1:54321/functions/v1/setup-password', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0'
      },
      body: JSON.stringify({
        password: 'TestPassword123!',
        // Simulate having access tokens from email confirmation
        access_token: 'fake-access-token',
        refresh_token: 'fake-refresh-token'
      })
    });
    
    console.log('   Password setup response status:', passwordResponse.status);
    const passwordResponseText = await passwordResponse.text();
    console.log('   Password setup response:', passwordResponseText);
    
    // Step 5: Direct password update test (what should work)
    console.log('\n5. Testing direct password update with admin client...');
    
    const { error: updateError } = await supabaseAdmin.auth.admin.updateUserById(
      createData.user.id,
      { password: 'DirectUpdate123!' }
    );
    
    if (updateError) {
      console.error('❌ Direct password update failed:', updateError);
    } else {
      console.log('✅ Direct password update successful');
    }
    
    // Step 6: Verify user can sign in
    console.log('\n6. Testing sign in with new password...');
    
    const supabaseClient = createClient(
      'http://127.0.0.1:54321',
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0'
    );
    
    // First confirm the email manually
    const { error: confirmError } = await supabaseAdmin.auth.admin.updateUserById(
      createData.user.id,
      { email_confirm: true }
    );
    
    if (confirmError) {
      console.error('Error confirming email:', confirmError);
    }
    
    const { data: signInData, error: signInError } = await supabaseClient.auth.signInWithPassword({
      email: testEmail,
      password: 'DirectUpdate123!'
    });
    
    if (signInError) {
      console.error('❌ Sign in failed:', signInError);
    } else {
      console.log('✅ Sign in successful:', signInData.user.email);
    }
    
    console.log('\n=== Test Complete ===');
    
  } catch (error) {
    console.error('Unexpected error:', error);
  }
}

// Run the test
testEmailFlow().catch(console.error); 