import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:statuses/data/models/document_entry.dart';
import 'package:statuses/data/services/document_action_service.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/document_notifier.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/ui/screens/status_detail_screen.dart';
import 'package:statuses/ui/theme/app_snack_bar.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/ui/widgets/app_loading_state.dart';
import 'package:statuses/ui/widgets/app_search_bar.dart';
import 'package:statuses/utils/file_utils.dart';

class DocumentsScreen extends StatelessWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final translations = Translations.of(context);
    final documents = context.select<DocumentNotifier, List<DocumentEntry>>(
      (notifier) => notifier.filteredDocuments,
    );
    final allDocuments = context.select<DocumentNotifier, List<DocumentEntry>>(
      (notifier) => notifier.documents,
    );
    final filter = context.select<DocumentNotifier, DocumentCategory?>(
      (notifier) => notifier.filter,
    );
    final searchQuery = context.select<DocumentNotifier, String>(
      (notifier) => notifier.searchQuery,
    );
    final isLoading = context.select<DocumentNotifier, bool>(
      (notifier) => notifier.isLoading,
    );
    final hasLoaded = context.select<DocumentNotifier, bool>(
      (notifier) => notifier.hasLoadedDocuments,
    );
    final error = context.select<DocumentNotifier, String?>(
      (notifier) => notifier.errorMessage,
    );
    final viewMode = context.select<StatusNotifier, ViewMode>(
      (notifier) => notifier.viewMode,
    );

    if (!hasLoaded && isLoading) {
      return AppLoadingState(message: translations.documents.loading);
    }
    if (error != null && allDocuments.isEmpty) {
      return _buildError(context, translations);
    }
    final hasSearchQuery = searchQuery.trim().isNotEmpty;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: AppSearchBar(
            hintText: translations.documents.search_hint,
            clearButtonTooltip: translations.documents.clear_search,
            value: searchQuery,
            onChanged: context.read<DocumentNotifier>().setSearchQuery,
          ),
        ),
        _buildToolbar(context, translations, filter, viewMode),
        if (isLoading) const LinearProgressIndicator(minHeight: 2),
        if (error != null) _buildInlineError(context, translations),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<DocumentNotifier>().refresh(),
            child: documents.isEmpty
                ? _buildEmpty(
                    context,
                    translations,
                    filter,
                    hasSearchQuery,
                  )
                : viewMode == ViewMode.grid
                    ? _buildGrid(context, documents, translations)
                    : _buildList(context, documents, translations),
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    Translations translations,
    DocumentCategory? filter,
    ViewMode viewMode,
  ) {
    final notifier = context.read<DocumentNotifier>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final menuWidth = math.min(
                  _filterMenuWidth(context, translations),
                  constraints.maxWidth,
                );
                return Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox(
                    width: menuWidth,
                    height: 48,
                    child: PopupMenuButton<_DocumentFilter>(
                      key: const ValueKey('documents_filter_button'),
                      position: PopupMenuPosition.under,
                      offset: const Offset(0, 8),
                      constraints: BoxConstraints.tightFor(width: menuWidth),
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppColors.darkPopupMenu
                          : null,
                      onSelected: (option) =>
                          notifier.setFilter(option.category),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: const _DocumentFilter(null),
                          child: Text(translations.documents.filter_all),
                        ),
                        for (final category in DocumentCategory.values)
                          PopupMenuItem(
                            value: _DocumentFilter(category),
                            child: Text(
                              _categoryLabel(translations, category),
                            ),
                          ),
                      ],
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              filter == null
                                  ? translations.documents.filter_all
                                  : _categoryLabel(translations, filter),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          IconButton(
            tooltip: viewMode == ViewMode.grid
                ? translations.settings.view_mode_list
                : translations.settings.view_mode_grid,
            onPressed: context.read<StatusNotifier>().toggleViewMode,
            icon: Icon(
              viewMode == ViewMode.grid
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
            ),
          ),
          IconButton(
            tooltip: translations.documents.refresh,
            onPressed: () => context.read<DocumentNotifier>().refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildGrid(
    BuildContext context,
    List<DocumentEntry> documents,
    Translations translations,
  ) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 190,
        mainAxisExtent: 176,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: documents.length,
      itemBuilder: (context, index) => _DocumentCard(
        entry: documents[index],
        translations: translations,
        onOpen: () => _openDocument(context, documents, index),
        onAction: (action) => _handleAction(context, documents[index], action),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    List<DocumentEntry> documents,
    Translations translations,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: documents.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (context, index) {
        final entry = documents[index];
        return ListTile(
          leading: _DocumentIcon(entry: entry, size: 44),
          title: Text(entry.fileName,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${_categoryLabel(translations, entry.category)}'
            ' · ${FileUtils.formatFileSize(entry.fileSize)}'
            ' · ${_formatDate(entry.lastModified)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => _openDocument(context, documents, index),
          trailing: _DocumentMenu(
            entry: entry,
            translations: translations,
            onSelected: (action) => _handleAction(context, entry, action),
          ),
        );
      },
    );
  }

  Widget _buildEmpty(
    BuildContext context,
    Translations translations,
    DocumentCategory? filter,
    bool hasSearchQuery,
  ) {
    final title = hasSearchQuery
        ? translations.documents.no_search_results
        : filter == null
            ? translations.documents.empty_title
            : translations.documents.no_filtered_files;
    final subtitle = hasSearchQuery
        ? translations.documents.search_empty_subtitle
        : translations.documents.empty_subtitle;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.55,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.folder_open_outlined, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context, Translations translations) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(translations.documents.load_error),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.read<DocumentNotifier>().refresh(),
              child: Text(translations.documents.refresh),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineError(BuildContext context, Translations translations) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          translations.documents.load_error,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
  }

  Future<void> _openDocument(
    BuildContext context,
    List<DocumentEntry> documents,
    int index,
  ) async {
    final entry = documents[index];
    if (entry.category == DocumentCategory.image ||
        entry.category == DocumentCategory.video) {
      final media = context
          .read<DocumentNotifier>()
          .documents
          .where(
            (document) =>
                document.category == DocumentCategory.image ||
                document.category == DocumentCategory.video,
          )
          .toList();
      final mediaIndex =
          media.indexWhere((document) => document.filePath == entry.filePath);
      if (mediaIndex < 0 || !context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StatusDetailScreen(
            statuses: media.map((file) => file.toStatusFile()).toList(),
            initialIndex: mediaIndex,
          ),
        ),
      );
      return;
    }

    try {
      await DocumentActionService().open(
        entry.filePath,
        mimeType: entry.mimeType,
      );
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      final message = error.code == 'NO_COMPATIBLE_APP'
          ? Translations.of(context).documents.no_compatible_app
          : Translations.of(context).documents.open_error;
      AppSnackBar.showError(context, message);
    }
  }

  Future<void> _handleAction(
    BuildContext context,
    DocumentEntry entry,
    _DocumentAction action,
  ) async {
    switch (action) {
      case _DocumentAction.open:
        final filtered = context.read<DocumentNotifier>().filteredDocuments;
        final index =
            filtered.indexWhere((item) => item.filePath == entry.filePath);
        if (index >= 0) await _openDocument(context, filtered, index);
        return;
      case _DocumentAction.share:
        final notifier = context.read<DownloadNotifier>();
        notifier.clearState();
        await notifier.shareFile(entry.filePath, mimeType: entry.mimeType);
        if (context.mounted && notifier.error != null) {
          AppSnackBar.showError(
            context,
            Translations.of(context).documents.share_error,
          );
        }
        return;
      case _DocumentAction.info:
        if (context.mounted) await _showInfo(context, entry);
        return;
      case _DocumentAction.delete:
        if (context.mounted) await _confirmDelete(context, entry);
        return;
    }
  }

  Future<void> _showInfo(BuildContext context, DocumentEntry entry) async {
    final translations = Translations.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkPopupMenu
            : null,
        title: Text(translations.documents.info_title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _InfoRow(label: translations.detail.name, value: entry.fileName),
              _InfoRow(
                label: translations.detail.type,
                value: entry.extension.isEmpty
                    ? translations.documents.unknown_format
                    : entry.extension,
              ),
              _InfoRow(
                label: translations.detail.size,
                value: FileUtils.formatFileSize(entry.fileSize),
              ),
              _InfoRow(
                label: translations.detail.date,
                value: _formatDateTime(entry.lastModified),
              ),
              _InfoRow(
                  label: translations.documents.location,
                  value: entry.filePath),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(translations.detail.close),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, DocumentEntry entry) async {
    final translations = Translations.of(context);
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkPopupMenu
            : null,
        title: Text(translations.documents.delete_title),
        content: Text(translations.documents.delete_message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(translations.saved.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              translations.saved.delete,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !context.mounted) return;
    try {
      await context.read<DocumentNotifier>().deleteDocument(entry);
      if (context.mounted) {
        AppSnackBar.showSuccess(
          context,
          Translations.of(context).documents.deleted,
        );
      }
    } on FileSystemException {
      if (context.mounted) {
        AppSnackBar.showError(
          context,
          Translations.of(context).documents.delete_error,
        );
      }
    }
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.entry,
    required this.translations,
    required this.onOpen,
    required this.onAction,
  });

  final DocumentEntry entry;
  final Translations translations;
  final VoidCallback onOpen;
  final ValueChanged<_DocumentAction> onAction;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Spacer(),
                  _DocumentMenu(
                    entry: entry,
                    translations: translations,
                    onSelected: onAction,
                  ),
                ],
              ),
              Expanded(
                child: Center(child: _DocumentIcon(entry: entry, size: 52)),
              ),
              Text(
                entry.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 3),
              Text(
                '${_categoryLabel(translations, entry.category)} · '
                '${FileUtils.formatFileSize(entry.fileSize)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentIcon extends StatelessWidget {
  const _DocumentIcon({required this.entry, required this.size});

  final DocumentEntry entry;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = switch (entry.category) {
      DocumentCategory.pdf => Icons.picture_as_pdf_rounded,
      DocumentCategory.text => Icons.description_outlined,
      DocumentCategory.spreadsheet => Icons.table_chart_outlined,
      DocumentCategory.presentation => Icons.slideshow_outlined,
      DocumentCategory.image => Icons.image_outlined,
      DocumentCategory.video => Icons.movie_outlined,
      DocumentCategory.audio => Icons.audio_file_outlined,
      DocumentCategory.archive => Icons.folder_zip_outlined,
      DocumentCategory.other => Icons.insert_drive_file_outlined,
    };
    return Icon(icon, size: size, color: AppColors.accent(context));
  }
}

class _DocumentMenu extends StatelessWidget {
  const _DocumentMenu({
    required this.entry,
    required this.translations,
    required this.onSelected,
  });

  final DocumentEntry entry;
  final Translations translations;
  final ValueChanged<_DocumentAction> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_DocumentAction>(
      tooltip: translations.documents.file_actions,
      icon: const Icon(Icons.more_vert, size: 20),
      color: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkPopupMenu
          : null,
      onSelected: onSelected,
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _DocumentAction.open,
          child: Text(translations.documents.open),
        ),
        PopupMenuItem(
          value: _DocumentAction.share,
          child: Text(translations.detail.share),
        ),
        PopupMenuItem(
          value: _DocumentAction.info,
          child: Text(translations.detail.info),
        ),
        PopupMenuItem(
          value: _DocumentAction.delete,
          child: Text(translations.saved.delete),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          SelectableText(value),
        ],
      ),
    );
  }
}

enum _DocumentAction { open, share, info, delete }

class _DocumentFilter {
  const _DocumentFilter(this.category);

  final DocumentCategory? category;
}

double _filterMenuWidth(BuildContext context, Translations translations) {
  final theme = Theme.of(context);
  final popupTheme = PopupMenuTheme.of(context);
  final labelStyle = theme.useMaterial3
      ? popupTheme.labelTextStyle?.resolve(const <WidgetState>{}) ??
          theme.textTheme.labelLarge
      : popupTheme.textStyle ?? theme.textTheme.titleMedium;
  final horizontalPadding = theme.useMaterial3 ? 24.0 : 32.0;
  final textScaler = MediaQuery.textScalerOf(context);
  final textDirection = Directionality.of(context);
  var maxItemWidth = 0.0;
  for (final label in [
    translations.documents.filter_all,
    for (final category in DocumentCategory.values)
      _categoryLabel(translations, category),
  ]) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: labelStyle),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    maxItemWidth = math.max(maxItemWidth, painter.width + horizontalPadding);
    painter.dispose();
  }
  final steppedWidth = (maxItemWidth / 56.0).ceil() * 56.0;
  return steppedWidth.clamp(112.0, 280.0);
}

final Map<String?, DateFormat> _dateFormatCache = {};
final Map<String?, DateFormat> _dateTimeFormatCache = {};

String _formatDate(DateTime date) {
  final format = _dateFormatCache.putIfAbsent(
    Intl.defaultLocale,
    () => DateFormat.yMd(),
  );
  return format.format(date);
}

String _formatDateTime(DateTime date) {
  final format = _dateTimeFormatCache.putIfAbsent(
    Intl.defaultLocale,
    () => DateFormat.yMd().add_jm(),
  );
  return format.format(date);
}

String _categoryLabel(Translations translations, DocumentCategory category) {
  return switch (category) {
    DocumentCategory.pdf => translations.documents.category_pdf,
    DocumentCategory.text => translations.documents.category_text,
    DocumentCategory.spreadsheet => translations.documents.category_spreadsheet,
    DocumentCategory.presentation =>
      translations.documents.category_presentation,
    DocumentCategory.image => translations.documents.category_image,
    DocumentCategory.video => translations.documents.category_video,
    DocumentCategory.audio => translations.documents.category_audio,
    DocumentCategory.archive => translations.documents.category_archive,
    DocumentCategory.other => translations.documents.category_other,
  };
}
