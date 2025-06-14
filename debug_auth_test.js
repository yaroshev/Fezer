const { createClient } = require('@supabase/supabase-js');

// Test both local and production configurations
const configs = {
  local: {
    url: 'http://127.0.0.1:54321',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0',
    serviceKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImV4cCI6MTk4MzgxMjk5Nn0.EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU'
  },
  production: {
    url: 'https://bpnwodgubpmhhkpoygip.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJwbndvZGd1YnBtaGhrcG95Z2lwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3MzU3ODgzMjIsImV4cCI6MjA1MTM2NDMyMn0.YmksNHOABMGG-Jt7jN6TUTpzJAYmtFANjUi0n_WCOjw',
    serviceKey: 'PROD_SERVICE_KEY_NEEDED'
  }
};

async function testAuthFlow(env = 'local') {
  console.log(`\n=== Testing ${env.toUpperCase()} Environment ===`);
  
  const config = configs[env];
  const supabaseAnon = createClient(config.url, config.anonKey);
  const supabaseAdmin = createClient(config.url, config.serviceKey);
  
  try {
    // Test 1: List existing users
    console.log('\n1. Checking existing users...');
    const { data: users, error: usersError } = await supabaseAdmin.auth.admin.listUsers();
    if (usersError) {
      console.error('Error listing users:', usersError);
    } else {
      console.log(`Found ${users.users.length} users`);
      users.users.forEach(user => {
        console.log(`- ${user.email} (${user.id}) - confirmed: ${!!user.email_confirmed_at}`);
      });
    }
    
    // Test 2: Create a test user
    console.log('\n2. Creating test user...');
    const testEmail = `test-${Date.now()}@example.com`;
    const { data: signUpData, error: signUpError } = await supabaseAnon.auth.signUp({
      email: testEmail,
      password: 'TempPassword123!'
    });
    
    if (signUpError) {
      console.error('Error creating user:', signUpError);
    } else {
      console.log('User created:', signUpData.user?.email);
      
      // Test 3: Try to update password with admin client
      if (signUpData.user) {
        console.log('\n3. Testing password update with admin client...');
        const { error: updateError } = await supabaseAdmin.auth.admin.updateUserById(
          signUpData.user.id,
          { password: 'NewPassword123!' }
        );
        
        if (updateError) {
          console.error('Error updating password:', updateError);
        } else {
          console.log('Password updated successfully');
        }
      }
    }
    
    // Test 4: Test PKCE flow simulation
    console.log('\n4. Testing PKCE code exchange simulation...');
    // This would require a real confirmation code, but we can test the API structure
    
    // Test 5: Test edge function call structure
    console.log('\n5. Testing edge function endpoint...');
    try {
      const response = await fetch(`${config.url}/functions/v1/setup-password`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${config.anonKey}`
        },
        body: JSON.stringify({
          password: 'Test123!',
          code: 'fake-code-for-testing'
        })
      });
      
      console.log('Edge function response status:', response.status);
      const responseText = await response.text();
      console.log('Edge function response:', responseText);
    } catch (fetchError) {
      console.error('Error calling edge function:', fetchError);
    }
    
  } catch (error) {
    console.error('Unexpected error:', error);
  }
}

// Test both environments
async function runTests() {
  try {
    await testAuthFlow('local');
    // await testAuthFlow('production'); // Need service key
  } catch (error) {
    console.error('Test failed:', error);
  }
}

// Run the tests
runTests().then(() => {
  console.log('\n=== Test Complete ===');
}).catch(error => {
  console.error('Test runner failed:', error);
}); 