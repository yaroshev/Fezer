import React from 'react';
import {
  View,
  Text,
  ActivityIndicator,
  StyleSheet
} from 'react-native';

const SessionRestorationScreen: React.FC = () => {
  return (
    <View style={styles.container}>
      <ActivityIndicator size="large" color="#007AFF" style={styles.spinner} />
      <Text style={styles.text}>Checking session...</Text>
    </View>
  );
};

const styles = StyleSheet.create({
  container: {
    flex: 1,
    justifyContent: 'center',
    alignItems: 'center',
    backgroundColor: '#FFFFFF',
    gap: 20,
  },
  spinner: {
    transform: [{ scale: 1.5 }],
  },
  text: {
    fontSize: 18,
    fontWeight: '500',
    color: '#8E8E93',
  },
});

export default SessionRestorationScreen; 