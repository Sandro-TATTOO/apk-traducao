import 'package:flutter/material.dart';
import '../utils/app_theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LingoAvatar 👋')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Saudação
            const Text(
              'Olá! Vamos aprender hoje?',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Escolha o que quer fazer:',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 30),

            // Ações Rápidas
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              children: [
                _buildActionCard(
                  icon: Icons.chat_bubble,
                  title: 'Conversar',
                  desc: 'Fale com o Avatar',
                  color: AppTheme.primary,
                  onTap: () {
                    Navigator.pushNamed(context, '/conversation');
                  },
                ),
                _buildActionCard(
                  icon: Icons.checklist,
                  title: 'Tarefas',
                  desc: 'Complete seus objetivos',
                  color: AppTheme.success,
                  onTap: () {
                    Navigator.pushNamed(context, '/tasks');
                  },
                ),
                _buildActionCard(
                  icon: Icons.book,
                  title: 'Lições',
                  desc: 'Aprenda novo conteúdo',
                  color: AppTheme.secondary,
                  onTap: () {},
                ),
                _buildActionCard(
                  icon: Icons.bar_chart,
                  title: 'Progresso',
                  desc: 'Veja sua evolução',
                  color: Colors.purpleAccent,
                  onTap: () {
                    Navigator.pushNamed(context, '/progress');
                  },
                ),
              ],
            ),

            const SizedBox(height: 30),

            // Sequência
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  AppTheme.primary,
                  AppTheme.primary.withOpacity(0.8)
                ]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '🔥 Sequência de Estudos',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '3 dias seguidos! Continue assim!',
                    style: TextStyle(color: Colors.white70),
                  ),
                  SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: 0.6,
                    backgroundColor: Colors.white24,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String desc,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 40, color: color),
              const SizedBox(height: 12),
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 4),
              Text(desc,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}