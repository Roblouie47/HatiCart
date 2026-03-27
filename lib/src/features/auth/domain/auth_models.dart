enum AuthAvailability { ready, setupRequired, unsupported }

class OnlineUserProfile {
  const OnlineUserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.createdAt,
    required this.updatedAt,
    this.photoUrl,
  });

  final String uid;
  final String email;
  final String displayName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? photoUrl;
}

class AuthSession {
  const AuthSession({
    required this.availability,
    required this.isAuthenticated,
    required this.message,
    this.profile,
  });

  const AuthSession.readySignedOut()
    : availability = AuthAvailability.ready,
      isAuthenticated = false,
      message = 'Sign in to sync households online.',
      profile = null;

  final AuthAvailability availability;
  final bool isAuthenticated;
  final String message;
  final OnlineUserProfile? profile;

  bool get canUseOnlineSync => availability == AuthAvailability.ready;
}

class HouseholdInvite {
  const HouseholdInvite({
    required this.inviteCode,
    required this.householdId,
    required this.householdName,
    required this.createdBy,
    required this.createdAt,
    required this.expiresAt,
    required this.maxUses,
    required this.currentUses,
    required this.active,
    required this.sharePayload,
  });

  final String inviteCode;
  final String householdId;
  final String householdName;
  final String createdBy;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int maxUses;
  final int currentUses;
  final bool active;
  final String sharePayload;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get hasRemainingUses => currentUses < maxUses;
}

class HouseholdJoinPreview {
  const HouseholdJoinPreview({
    required this.inviteCode,
    required this.householdId,
    required this.householdName,
    required this.createdByName,
    required this.expiresAt,
    required this.currentUses,
    required this.maxUses,
    required this.isAlreadyMember,
    required this.isValid,
    required this.message,
  });

  final String inviteCode;
  final String householdId;
  final String householdName;
  final String createdByName;
  final DateTime expiresAt;
  final int currentUses;
  final int maxUses;
  final bool isAlreadyMember;
  final bool isValid;
  final String message;
}
