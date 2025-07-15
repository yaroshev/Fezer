import React, {useMemo} from 'react';
import {
  View,
  Text,
  StyleSheet,
  ScrollView,
  Image,
  FlatList,
} from 'react-native';
import Ionicons from 'react-native-vector-icons/Ionicons';
import {useAuth} from '../contexts/AuthContext';
import {theme} from '../styles/theme';
import ModernButton from '../components/ModernButton';

// Helper types --------------------------------------------------------------
interface PhoneNumber {
  id: string;
  number: string;
  label?: string;
  is_primary?: boolean;
}

interface Credential {
  id: string;
  title: string;
  file_url?: string;
}

// Styles -------------------------------------------------------------------
const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: theme.colors.light.backgroundTertiary,
  },
  headerCard: {
    margin: theme.spacing.lg,
    backgroundColor: theme.colors.light.background,
    borderRadius: theme.borderRadius.xl,
    padding: theme.spacing.lg,
    ...theme.shadows.sm,
  },
  headerContent: {
    flexDirection: 'row',
    alignItems: 'center',
  },
  avatarWrapper: {
    marginRight: theme.spacing.md,
  },
  avatar: {
    width: 80,
    height: 80,
    borderRadius: 40,
  },
  detailsWrapper: {
    flex: 1,
  },
  displayName: {
    fontSize: theme.typography.sizes.xl,
    fontWeight: theme.typography.weights.semibold,
    color: theme.colors.light.text,
  },
  roleBadge: {
    alignSelf: 'flex-start',
    paddingHorizontal: 10,
    paddingVertical: 4,
    borderRadius: 15,
    marginTop: 4,
  },
  roleText: {
    fontSize: theme.typography.sizes.xs,
    fontWeight: theme.typography.weights.medium,
    color: theme.colors.light.primary,
  },
  companyName: {
    marginTop: 4,
    fontSize: theme.typography.sizes.md,
    color: theme.colors.light.textSecondary,
  },
  email: {
    marginTop: 2,
    fontSize: theme.typography.sizes.sm,
    color: theme.colors.light.textTertiary,
  },

  sectionCard: {
    marginHorizontal: theme.spacing.lg,
    marginTop: theme.spacing.md,
    backgroundColor: theme.colors.light.background,
    borderRadius: theme.borderRadius.lg,
    paddingHorizontal: theme.spacing.lg,
    paddingVertical: theme.spacing.md,
    ...theme.shadows.sm,
  },
  sectionHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    marginBottom: theme.spacing.sm,
  },
  sectionHeaderInline: {
    flexDirection: 'row',
    alignItems: 'center',
    marginHorizontal: theme.spacing.lg,
    marginTop: theme.spacing.xl,
    marginBottom: theme.spacing.sm,
  },
  sectionHeaderText: {
    marginLeft: 6,
    fontSize: theme.typography.sizes.lg,
    fontWeight: theme.typography.weights.semibold,
    color: theme.colors.light.text,
  },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    paddingVertical: 8,
  },
  rowIcon: {
    width: 24,
  },
  rowContent: {
    marginLeft: 8,
    flex: 1,
  },
  rowLabel: {
    fontSize: theme.typography.sizes.sm,
    color: theme.colors.light.textSecondary,
    marginBottom: 2,
  },
  rowValue: {
    fontSize: theme.typography.sizes.md,
    color: theme.colors.light.text,
  },
  credentialsContainer: {
    marginBottom: theme.spacing.xl,
  },
  credentialCard: {
    width: 140,
    height: 80,
    backgroundColor: theme.colors.light.background,
    borderRadius: theme.borderRadius.lg,
    padding: theme.spacing.md,
    marginRight: theme.spacing.md,
    justifyContent: 'space-between',
    ...theme.shadows.sm,
  },
  credentialText: {
    fontSize: theme.typography.sizes.sm,
    fontWeight: theme.typography.weights.medium,
    color: theme.colors.light.text,
  },
  logoutContainer: {
    marginHorizontal: theme.spacing.lg,
    marginBottom: theme.spacing.xl,
  },
});

// Helper Components ---------------------------------------------------------
const SectionCard: React.FC<{title: string; icon: string; children: React.ReactNode}> = ({title, icon, children}) => {
  return (
    <View style={styles.sectionCard}>
      <View style={styles.sectionHeader}>
        <Ionicons name={icon} size={16} color={theme.colors.light.primary} />
        <Text style={styles.sectionHeaderText}>{title}</Text>
      </View>
      {children}
    </View>
  );
};

const Row: React.FC<{
  icon: string;
  label: string;
  value?: string;
  multiline?: boolean;
}> = ({icon, label, value, multiline}) => {
  if (!value) return null;
  return (
    <View style={styles.row}>
      <Ionicons name={icon} size={16} color={theme.colors.light.textSecondary} style={styles.rowIcon} />
      <View style={styles.rowContent}>
        <Text style={styles.rowLabel}>{label}</Text>
        <Text
          style={[styles.rowValue, multiline && {flexWrap: 'wrap', width: '100%'}]}
          numberOfLines={multiline ? undefined : 1}>
          {value}
        </Text>
      </View>
    </View>
  );
};

// Utilities --------------------------------------------------------------
const formatDate = (dateStr: string) => {
  const date = new Date(dateStr);
  return date.toLocaleDateString();
};

const badgeColor = (role: string) => {
  switch (role.toLowerCase()) {
    case 'admin':
      return {backgroundColor: 'rgba(255,59,48,0.12)'}; // red tint
    case 'client':
      return {backgroundColor: 'rgba(0,122,255,0.12)'}; // blue tint
    default:
      return {backgroundColor: 'rgba(52,199,89,0.12)'}; // green tint (employee)
  }
};

// Screen --------------------------------------------------------------------
export default function ProfileScreen() {
  const {user, logout} = useAuth();

  // Placeholder data ‑ replace with real fetch hooks/services later
  const phoneNumbers: PhoneNumber[] = useMemo(
    () =>
      user?.phone_numbers ?? [
        {id: '1', number: '+1 (555) 123-4567', label: 'Mobile', is_primary: true},
      ],
    [user],
  );

  const credentials: Credential[] = useMemo(
    () =>
      user?.credentials ?? [
        {id: 'cred-1', title: 'OSHA Certificate'},
        {id: 'cred-2', title: 'Forklift License'},
        {id: 'cred-3', title: 'CPR Certified'},
      ],
    [user],
  );

  const handleLogout = async () => {
    await logout();
  };

  // Derived helpers ---------------------------------------------------------
  const fullName = `${user?.first_name ?? ''} ${user?.last_name ?? ''}`.trim();
  const roleDisplay =
    user?.role
      ? user.role.charAt(0).toUpperCase() + user.role.slice(1)
      : undefined;

  return (
    <ScrollView style={styles.container} contentInsetAdjustmentBehavior="automatic">
      {/* Header --------------------------------------------------------- */}
      <View style={styles.headerCard}>
        <View style={styles.headerContent}>
          {/* Avatar */}
          <View style={styles.avatarWrapper}>
            {user?.avatar_url ? (
              <Image source={{uri: user.avatar_url}} style={styles.avatar} />
            ) : (
              <Ionicons name="person-circle" size={80} color={theme.colors.light.textTertiary} />
            )}
            {/* Edit overlay could be added here later */}
          </View>

          {/* Details */}
          <View style={styles.detailsWrapper}>
            <Text style={styles.displayName}>{fullName || 'Unknown User'}</Text>
            {roleDisplay ? (
              <View style={[styles.roleBadge, badgeColor(roleDisplay)]}>
                <Text style={styles.roleText}>{roleDisplay}</Text>
              </View>
            ) : null}
            {user?.company_name ? (
              <Text style={styles.companyName}>{user.company_name}</Text>
            ) : null}
            {user?.email ? <Text style={styles.email}>{user.email}</Text> : null}
          </View>
        </View>
      </View>

      {/* Personal Information ------------------------------------------- */}
      <SectionCard title="Personal Information" icon="person" >
        <Row icon="person" label="First Name" value={user?.first_name} />
        <Row icon="person" label="Last Name" value={user?.last_name} />
        {user?.date_of_birth ? (
          <Row icon="calendar" label="Date of Birth" value={formatDate(user.date_of_birth)} />
        ) : null}
        {user?.bio ? <Row icon="text" label="Bio" value={user.bio} multiline /> : null}
      </SectionCard>

      {/* Contact Information ------------------------------------------- */}
      <SectionCard title="Contact Information" icon="call">
        {phoneNumbers.map(p => (
          <Row
            key={p.id}
            icon="call"
            label={`${p.label ?? 'Phone'}${p.is_primary ? ' (Primary)' : ''}`}
            value={p.number}
          />
        ))}
      </SectionCard>

      {/* Professional Information -------------------------------------- */}
      <SectionCard title="Professional Information" icon="briefcase">
        {user?.company_name ? (
          <Row icon="business" label="Company" value={user.company_name} />
        ) : null}
        {user?.department ? (
          <Row icon="pricetag" label="Department" value={user.department} />
        ) : null}
        {user?.position ? (
          <Row icon="briefcase" label="Position" value={user.position} />
        ) : null}
        {user?.start_date ? (
          <Row icon="calendar" label="Start Date" value={formatDate(user.start_date)} />
        ) : null}
      </SectionCard>

      {/* Credentials ---------------------------------------------------- */}
      <View style={styles.credentialsContainer}>
        <View style={styles.sectionHeaderInline}>
          <Ionicons name="document" size={16} color={theme.colors.light.primary} />
          <Text style={styles.sectionHeaderText}>Credentials</Text>
        </View>
        <FlatList
          horizontal
          data={credentials}
          keyExtractor={item => item.id}
          showsHorizontalScrollIndicator={false}
          contentContainerStyle={{paddingHorizontal: theme.spacing.lg}}
          renderItem={({item}) => (
            <View style={styles.credentialCard}>
              <Ionicons name="document-text" size={24} color={theme.colors.light.primary} />
              <Text style={styles.credentialText}>{item.title}</Text>
            </View>
          )}
        />
      </View>

      {/* Logout button ------------------------------------------------- */}
      <View style={styles.logoutContainer}>
        <ModernButton title="Logout" onPress={handleLogout} variant="secondary" />
      </View>
    </ScrollView>
  );
} 