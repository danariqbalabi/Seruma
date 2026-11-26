import 'package:flutter/material.dart';

import 'core/design.dart';

void main() => runApp(const Seruma());

class Seruma extends StatelessWidget {
  const Seruma({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Seruma',
    debugShowCheckedModeBanner: false,
    theme: serumaTheme(),
    home: const Welcome(),
  );
}
