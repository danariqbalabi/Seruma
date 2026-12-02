import 'package:flutter/material.dart';

import '../core/design.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.name,
    required this.initial,
    this.workers,
    this.account,
    required this.tenure,
    required this.agreementVersion,
  });

  final String name;
  final String initial;
  final String? workers;
  final String? account;
  final String tenure;
  final String agreementVersion;

  @override
  Widget build(BuildContext context) => HandoffGradient(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          const Text(
            'Profil',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w600,
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: inkShadow,
                  blurRadius: 30,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: blueWash,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [
                        BoxShadow(color: outline, spreadRadius: 2),
                      ],
                    ),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: brand,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    workers == null ? 'Pekerja' : 'Keluarga',
                    style: const TextStyle(fontSize: 13, color: muted),
                  ),
                  if (account case final String identity)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        identity,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: muted),
                      ),
                    ),
                  const SizedBox(height: 16),
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        if (workers case final String count) ...[
                          Expanded(
                            child: _ProfileStat('users', count, 'Pekerja'),
                          ),
                          const VerticalDivider(width: 1),
                        ],
                        Expanded(
                          child: _ProfileStat(
                            'clock',
                            tenure,
                            'Masa kerja',
                            blue: true,
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: _ProfileStat(
                            'doccheck',
                            agreementVersion,
                            'Perjanjian',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat(this.icon, this.value, this.label, {this.blue = false});
  final String icon;
  final String value;
  final String label;
  final bool blue;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 4,
    children: [
      CircleAvatar(
        radius: 18,
        backgroundColor: blue ? blueWash : seaMist,
        child: HandoffIcon(icon, size: 18, color: brand),
      ),
      Text(
        value,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: muted),
      ),
    ],
  );
}

class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.avatar,
    this.demo = false,
    this.onTap,
  });

  final String icon;
  final String title;
  final String? subtitle;
  final String? avatar;
  final bool demo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: line),
    ),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      onTap: onTap,
      minTileHeight: subtitle == null ? 56 : 64,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      leading: avatar == null
          ? HandoffIcon(icon, size: 22, color: muted)
          : Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: brand,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                avatar!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: subtitle == null ? 14 : 15,
          fontWeight: subtitle == null ? FontWeight.w500 : FontWeight.w600,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: const TextStyle(fontSize: 13, color: muted)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          if (demo)
            const DecoratedBox(
              decoration: BoxDecoration(
                color: blueWash,
                borderRadius: BorderRadius.all(Radius.circular(16)),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  'Demo',
                  style: TextStyle(
                    color: brand,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          const HandoffIcon('chevr', size: 20, color: muted),
        ],
      ),
    ),
  );
}
