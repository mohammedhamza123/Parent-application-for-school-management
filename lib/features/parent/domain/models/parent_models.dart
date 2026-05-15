class ParentOverview {
  ParentOverview({
    required this.parentName,
    required this.parentUsername,
    required this.student,
    required this.wallet,
    required this.transactions,
    required this.notifications,
  });

  final String parentName;
  final String parentUsername;
  final ParentStudentProfile student;
  final ParentWalletInfo wallet;
  final List<ParentTransaction> transactions;
  final List<ParentNotification> notifications;

  factory ParentOverview.fromJson(Map<String, dynamic> json) {
    return ParentOverview(
      parentName: json['parent_name'] as String? ?? '',
      parentUsername: json['parent_username'] as String? ?? '',
      student: ParentStudentProfile.fromJson(
        (json['student'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{},
      ),
      wallet: ParentWalletInfo.fromJson(
        (json['wallet'] as Map?)?.cast<String, dynamic>() ??
            <String, dynamic>{},
      ),
      transactions: (json['transactions'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (item) => ParentTransaction.fromJson(item.cast<String, dynamic>()),
          )
          .toList(growable: false),
      notifications: (json['notifications'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (item) => ParentNotification.fromJson(item.cast<String, dynamic>()),
          )
          .toList(growable: false),
    );
  }
}

class ParentStudentProfile {
  ParentStudentProfile({
    required this.studentId,
    required this.fullName,
    required this.studentCode,
    required this.stage,
    required this.gradeLevel,
    required this.nationalId,
    required this.photoUrl,
    required this.bloodType,
    required this.hasChronicDisease,
    required this.chronicDiseaseDetails,
    required this.qrCodeData,
    required this.cardExpiryYear,
    this.cardIssuedAt,
    this.cardIssuedBy = '',
    this.cardIssueCount = 0,
  });

  final int studentId;
  final String fullName;
  final String studentCode;
  final String stage;
  final String gradeLevel;
  final String nationalId;
  final String photoUrl;
  final String bloodType;
  final bool hasChronicDisease;
  final String chronicDiseaseDetails;
  final String qrCodeData;
  final int cardExpiryYear;
  final DateTime? cardIssuedAt;
  final String cardIssuedBy;
  final int cardIssueCount;

  factory ParentStudentProfile.fromJson(Map<String, dynamic> json) {
    return ParentStudentProfile(
      studentId: json['student_id'] as int? ?? 0,
      fullName: json['full_name'] as String? ?? '',
      studentCode: json['student_code'] as String? ?? '',
      stage: json['stage'] as String? ?? '',
      gradeLevel: json['grade_level'] as String? ?? '',
      nationalId: json['national_id'] as String? ?? '',
      photoUrl: json['photo_url'] as String? ?? '',
      bloodType: json['blood_type'] as String? ?? '',
      hasChronicDisease: json['has_chronic_disease'] as bool? ?? false,
      chronicDiseaseDetails: json['chronic_disease_details'] as String? ?? '',
      qrCodeData: json['qr_code_data'] as String? ?? '',
      cardExpiryYear: json['card_expiry_year'] as int? ?? 0,
      cardIssuedAt: (json['card_issued_at'] as String?) == null
          ? null
          : DateTime.tryParse(json['card_issued_at'] as String),
      cardIssuedBy: json['card_issued_by'] as String? ?? '',
      cardIssueCount: json['card_issue_count'] as int? ?? 0,
    );
  }
}

class ParentWalletInfo {
  ParentWalletInfo({
    required this.balance,
    required this.todaySpent,
    this.dailySpendingLimit,
    this.remainingDailyLimit,
  });

  final double balance;
  final double todaySpent;
  final double? dailySpendingLimit;
  final double? remainingDailyLimit;

  bool get hasDailyLimit =>
      dailySpendingLimit != null && dailySpendingLimit! > 0;

  factory ParentWalletInfo.fromJson(Map<String, dynamic> json) {
    return ParentWalletInfo(
      balance: (json['balance'] as num?)?.toDouble() ?? 0,
      todaySpent: (json['today_spent'] as num?)?.toDouble() ?? 0,
      dailySpendingLimit: (json['daily_spending_limit'] as num?)?.toDouble(),
      remainingDailyLimit: (json['remaining_daily_limit'] as num?)?.toDouble(),
    );
  }
}

class ParentTransaction {
  ParentTransaction({
    required this.id,
    required this.studentId,
    required this.transactionType,
    required this.amount,
    required this.balanceBefore,
    required this.balanceAfter,
    required this.createdAt,
    this.invoiceId,
    this.note,
  });

  final int id;
  final int studentId;
  final String transactionType;
  final double amount;
  final double balanceBefore;
  final double balanceAfter;
  final DateTime? createdAt;
  final int? invoiceId;
  final String? note;

  bool get isPurchase => transactionType.toLowerCase() == 'purchase';
  bool get isRecharge => transactionType.toLowerCase() == 'recharge';

  factory ParentTransaction.fromJson(Map<String, dynamic> json) {
    return ParentTransaction(
      id: json['id'] as int? ?? 0,
      studentId: json['student_id'] as int? ?? 0,
      transactionType: json['transaction_type'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      balanceBefore: (json['balance_before'] as num?)?.toDouble() ?? 0,
      balanceAfter: (json['balance_after'] as num?)?.toDouble() ?? 0,
      createdAt: (json['created_at'] as String?) == null
          ? null
          : DateTime.tryParse(json['created_at'] as String),
      invoiceId: json['invoice_id'] as int?,
      note: json['note'] as String?,
    );
  }
}

class ParentNotification {
  ParentNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.isImportant,
    this.createdAt,
  });

  final int id;
  final String title;
  final String body;
  final bool isImportant;
  final DateTime? createdAt;

  factory ParentNotification.fromJson(Map<String, dynamic> json) {
    return ParentNotification(
      id: json['id'] as int? ?? 0,
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      isImportant: json['is_important'] as bool? ?? false,
      createdAt: (json['created_at'] as String?) == null
          ? null
          : DateTime.tryParse(json['created_at'] as String),
    );
  }
}
