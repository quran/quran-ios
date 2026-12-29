import AnnotationsService
import HelpFeature
import QuranAnnotations
import QuranKit
import QuranTextKit
import UIKit

@MainActor
struct AyahSetBuilder {
    init(
        ayahBookmarkCollectionService: AyahBookmarkCollectionService,
        ayahHighlightService: MobileSyncAyahHighlightService,
        quranTextDataService: QuranTextDataService,
        navigateToAyah: @escaping (AyahNumber) -> Void,
        openHelp: @escaping (HelpTopic) -> Void
    ) {
        self.ayahBookmarkCollectionService = ayahBookmarkCollectionService
        self.ayahHighlightService = ayahHighlightService
        self.quranTextDataService = quranTextDataService
        self.navigateToAyah = navigateToAyah
        self.openHelp = openHelp
    }

    func buildCollection(
        _ collection: AyahBookmarkCollection,
        collectionDeleted: @escaping () -> Void
    ) -> UIViewController {
        build(
            dataSource: BookmarkCollectionAyahSetDataSource(
                collection: collection,
                service: ayahBookmarkCollectionService
            ),
            dataSourceDeleted: collectionDeleted
        )
    }

    func buildHighlights(color: HighlightColor, highlights: [HighlightedAyah]) -> UIViewController {
        build(
            dataSource: HighlightAyahSetDataSource(
                color: color,
                initialHighlights: highlights,
                service: ayahHighlightService
            ),
            dataSourceDeleted: {}
        )
    }

    private let ayahBookmarkCollectionService: AyahBookmarkCollectionService
    private let ayahHighlightService: MobileSyncAyahHighlightService
    private let quranTextDataService: QuranTextDataService
    private let navigateToAyah: (AyahNumber) -> Void
    private let openHelp: (HelpTopic) -> Void

    private func build(
        dataSource: any AyahSetDataSource,
        dataSourceDeleted: @escaping () -> Void
    ) -> UIViewController {
        let viewModel = AyahSetViewModel(
            dataSource: dataSource,
            quranTextDataService: quranTextDataService,
            navigateToAyah: navigateToAyah,
            openHelp: openHelp,
            dataSourceDeleted: dataSourceDeleted
        )
        return AyahSetViewController(viewModel: viewModel)
    }
}
