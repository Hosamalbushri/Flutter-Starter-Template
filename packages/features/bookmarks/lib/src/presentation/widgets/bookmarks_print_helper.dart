import 'dart:isolate';

import 'package:app_ui/app_ui.dart';
import 'package:document_engine/document_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:localization/localization.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/entities/bookmark.dart';

/// Generates, previews, prints, shares, and exports a PDF/tabular report of
/// [Bookmark] items via `document_engine` and [UnifiedPrintHelper].
abstract final class BookmarksPrintHelper {
  static DocumentDataset buildDataset({
    required List<Bookmark> bookmarks,
    required String reportTitle,
    required String titleColumnLabel,
    required String urlColumnLabel,
    required String tagsColumnLabel,
    required String dateColumnLabel,
  }) {
    final columns = <DocumentColumn>[
      DocumentColumn.text(id: 'title', label: titleColumnLabel),
      DocumentColumn.text(id: 'url', label: urlColumnLabel),
      DocumentColumn.text(id: 'tags', label: tagsColumnLabel),
      DocumentColumn(
        id: 'created_at',
        label: dateColumnLabel,
        type: ColumnType.date,
      ),
    ];

    final definition = DocumentDefinition(
      id: 'bookmarks_print',
      title: reportTitle,
      columns: columns,
    );

    final rows = [
      for (var i = 0; i < bookmarks.length; i++)
        DocumentRow(
          index: i,
          cells: <String, DocumentValue>{
            'title': TextDocumentValue(bookmarks[i].title),
            'url': TextDocumentValue(bookmarks[i].url),
            'tags': TextDocumentValue(bookmarks[i].tags.join(', ')),
            'created_at': DateDocumentValue(bookmarks[i].createdAt),
          },
        ),
    ];

    return DocumentDataset(definition: definition, rows: rows);
  }

  /// Builds PDF bytes for [bookmarks] using [PdfReportRenderer].
  static Future<Uint8List> buildPdfBytes({
    required List<Bookmark> bookmarks,
    required String reportTitle,
    required String titleColumnLabel,
    required String urlColumnLabel,
    required String tagsColumnLabel,
    required String dateColumnLabel,
    bool isRtl = false,
    PdfReportOptions options = const PdfReportOptions(),
  }) async {
    final dataset = buildDataset(
      bookmarks: bookmarks,
      reportTitle: reportTitle,
      titleColumnLabel: titleColumnLabel,
      urlColumnLabel: urlColumnLabel,
      tagsColumnLabel: tagsColumnLabel,
      dateColumnLabel: dateColumnLabel,
    );
    final report = ReportDefinition(
      id: 'bookmarks_report',
      title: reportTitle,
      columns: dataset.definition.columns,
      textDirection: isRtl
          ? DocumentTextDirection.rtl
          : DocumentTextDirection.ltr,
    );

    final renderer = PdfReportRenderer(options: options);
    final bytes = await renderer.render(report, dataset);
    return Uint8List.fromList(bytes);
  }

  /// Opens the unified preview, print, share, and export page for [bookmarks].
  static Future<void> openPreview(
    BuildContext context, {
    required List<Bookmark> bookmarks,
  }) async {
    final l10n = context.l10n;
    if (bookmarks.isEmpty) {
      AppSnackbar.show(
        context,
        message: l10n.bookmarksPrintEmpty,
        variant: AppSnackbarVariant.warning,
      );
      return;
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final reportTitle = l10n.bookmarksAppBarTitle;
    final titleColumnLabel = l10n.bookmarkTitleLabel;
    final urlColumnLabel = l10n.bookmarkUrlLabel;
    final tagsColumnLabel = l10n.bookmarkTagsLabel;
    final dateColumnLabel = l10n.bookmarksTabRecent;
    final snapshot = List<Bookmark>.unmodifiable(bookmarks);

    final columns = <DocumentColumn>[
      DocumentColumn.text(id: 'title', label: titleColumnLabel),
      DocumentColumn.text(id: 'url', label: urlColumnLabel),
      DocumentColumn.text(id: 'tags', label: tagsColumnLabel),
      DocumentColumn(
        id: 'created_at',
        label: dateColumnLabel,
        type: ColumnType.date,
      ),
    ];

    final config = UnifiedPrintConfig(
      title: l10n.bookmarksPrintAction,
      fileNamePrefix: 'bookmarks_report',
      datasetBuilder: (_) => kIsWeb
          ? Future.value(
              buildDataset(
                bookmarks: snapshot,
                reportTitle: reportTitle,
                titleColumnLabel: titleColumnLabel,
                urlColumnLabel: urlColumnLabel,
                tagsColumnLabel: tagsColumnLabel,
                dateColumnLabel: dateColumnLabel,
              ),
            )
          : Isolate.run(
              () => buildDataset(
                bookmarks: snapshot,
                reportTitle: reportTitle,
                titleColumnLabel: titleColumnLabel,
                urlColumnLabel: urlColumnLabel,
                tagsColumnLabel: tagsColumnLabel,
                dateColumnLabel: dateColumnLabel,
              ),
            ),
      emptyMessage: l10n.bookmarksPrintEmpty,
      reportDefinition: ReportDefinition(
        id: 'bookmarks_report',
        title: reportTitle,
        columns: columns,
        textDirection: isRtl
            ? DocumentTextDirection.rtl
            : DocumentTextDirection.ltr,
      ),
      pdfOptions: const PdfReportOptions(
        stripedRows: true,
      ),
    );

    await UnifiedPrintHelper.openPreview(context, config: config);
  }
}
