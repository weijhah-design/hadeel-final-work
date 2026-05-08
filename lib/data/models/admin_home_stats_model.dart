

class AdminHomeStatsModel {
  final int totalCompanies;
  final int pendingJoinRequests;
  final int supportMessages;

  const AdminHomeStatsModel({
    required this.totalCompanies,
    required this.pendingJoinRequests,
    required this.supportMessages,
  });

  factory AdminHomeStatsModel.empty() {
    return const AdminHomeStatsModel(
      totalCompanies: 0,
      pendingJoinRequests: 0,
      supportMessages: 0,
    );
  }
}