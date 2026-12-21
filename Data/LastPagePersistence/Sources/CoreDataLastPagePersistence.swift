//
//  CoreDataLastPagePersistence.swift
//  Quran
//
//  Created by Afifi, Mohamed on 11/1/20.
//  Copyright © 2020 Quran.com. All rights reserved.
//

import CoreData
import CoreDataModel
import CoreDataPersistence
import Foundation
import QuranKit

public final class CoreDataLastPagePersistence: LastPagePersistence {
    // MARK: Lifecycle

    public init(stack: CoreDataStack) {
        context = stack.newBackgroundContext()
    }

    // MARK: Public

    public func retrieveAll() async throws -> [LastPagePersistenceModel] {
        try await context.perform { context in
            let request: NSFetchRequest<MO_LastPage> = MO_LastPage.fetchRequest()
            request.sortDescriptors = [NSSortDescriptor(key: Schema.LastPage.modifiedOn, ascending: false)]
            let lastPages = try context.fetch(request)
            return lastPages.prefix(Self.maxNumberOfLastPages).compactMap { LastPagePersistenceModel($0) }
        }
    }

    // MARK: Private

    private static let maxNumberOfLastPages = 10

    private let context: NSManagedObjectContext
}

private extension LastPagePersistenceModel {
    init?(_ other: MO_LastPage) {
        let mushaf = QuranPageMushaf(rawValue: other.mushafID) ?? .madani1405
        guard let page = Page(quran: mushaf.quran, pageNumber: Int(other.page)) else {
            return nil
        }
        self.init(
            page: page,
            createdOn: other.createdOn ?? Date(),
            modifiedOn: other.modifiedOn ?? Date()
        )
    }
}
