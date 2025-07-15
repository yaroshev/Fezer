import React from 'react';
import {View, Text, StyleSheet, ScrollView} from 'react-native';
import {theme} from '../styles/theme';

export default function ProjectsScreen() {
  return (
    <ScrollView style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>My Projects</Text>
      </View>

      <View style={styles.content}>
        <View style={styles.card}>
          <Text style={styles.cardTitle}>Active Projects</Text>
          <Text style={styles.cardDescription}>
            View and manage your current project assignments
          </Text>
        </View>

        <View style={styles.card}>
          <Text style={styles.cardTitle}>Project History</Text>
          <Text style={styles.cardDescription}>
            Browse through your completed projects
          </Text>
        </View>

        <View style={styles.card}>
          <Text style={styles.cardTitle}>Blueprints</Text>
          <Text style={styles.cardDescription}>
            Access project blueprints and floor plans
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