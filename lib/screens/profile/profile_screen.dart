import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/async_state_views.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Builder(
        builder: (_) {
          if (auth.profileError != null && auth.profile == null) {
            return ErrorStateView(
              message: auth.profileError!,
              onRetry: auth.retryProfile,
            );
          }
          if (auth.isProfileLoading && auth.profile == null) {
            return const LoadingStateView(message: 'Loading profile…');
          }

          final user = auth.profile;
          final name = user?.displayName ?? 'Unknown user';
          final email = user?.email ?? '';
          final attendedCount = user?.attendedCount ?? 0;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: AppTheme.primarySoft,
                        child: Text(
                          name[0].toUpperCase(),
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(
                                color: AppTheme.primaryDark,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        name,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFDCFCE7),
                    child: Icon(
                      Icons.verified_outlined,
                      color: AppTheme.success,
                    ),
                  ),
                  title: const Text('Events attended'),
                  subtitle: const Text('Completed check-ins'),
                  trailing: Text(
                    '$attendedCount',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: AppTheme.success,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: auth.isSubmitting ? null : () => auth.logout(),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Log out'),
              ),
            ],
          );
        },
      ),
    );
  }
}
