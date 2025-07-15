import React from 'react';
import {View, Text, StyleSheet, ScrollView} from 'react-native';
import {theme} from '../styles/theme';

export default function ToolsScreen() {
  return (
    <ScrollView style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>My Tools</Text>
      </View>

      <View style={styles.content}>
        <View style={styles.card}>
          <Text style={styles.cardTitle}>Assigned Tools</Text>
          <Text style={styles.cardDescription}>
            View and manage your currently assigned tools
          </Text>
        </View>

        <View style={styles.card}>
          <Text style={styles.cardTitle}>Tool Scanner</Text>
          <Text style={styles.cardDescription}>
            Scan QR codes to check out or return tools
          </Text>
        </View>

        <View style={styles.card}>
          <Text style={styles.cardTitle}>Tool History</Text>
          <Text style={styles.cardDescription}>
            Review your tool usage history and logs
          </Text>
        </View>
      </View>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: theme.colors.background,
  },
  header: {
    padding: theme.spacing.lg,
    backgroundColor: theme.colors.primary,
  },
  title: {
    fontSize: theme.typography.sizes.xl,
    fontWeight: theme.typography.weights.bold,
    color: theme.colors.white,
  },
  content: {
    padding: theme.spacing.lg,
  },
  card: {
    backgroundColor: theme.colors.white,
    padding: theme.spacing.lg,
    marginBottom: theme.spacing.md,
    borderRadius: theme.borderRadius.md,
    ...theme.shadows.light,
  },
  cardTitle: {
    fontSize: theme.typography.sizes.lg,
    fontWeight: theme.typography.weights.semibold,
    color: theme.colors.text,
    marginBottom: theme.spacing.xs,
  },
  cardDescription: {
    fontSize: theme.typography.sizes.md,
    color: theme.colors.textSecondary,
    lineHeight: 20,
  },
}); 