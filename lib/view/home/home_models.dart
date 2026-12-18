part of '../home_page.dart';

class _HomeSection {
  final String title;
  final List<MediaModel> items;
  final String? listType;
  final int total;
  final bool featured;
  final bool isLoading;
  final String? errorMessage;

  _HomeSection({
    required this.title,
    required this.items,
    this.listType,
    this.total = 0,
    this.featured = false,
    this.isLoading = false,
    this.errorMessage,
  });
}
