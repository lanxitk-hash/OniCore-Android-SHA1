import 'package:flutter/material.dart';

class ToolItem {
  final String id, title, description, category, intent;
  final IconData icon;
  final bool miui, hyperos, android;
  const ToolItem({required this.id, required this.title, required this.description, required this.category, required this.intent, required this.icon, this.miui=true, this.hyperos=true, this.android=true});
}
