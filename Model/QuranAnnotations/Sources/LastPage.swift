//
//  LastPage.swift
//  Quran
//
//  Created by Mohamed Afifi on 11/5/16.
//

import Foundation
import QuranKit

public struct LastPage: Equatable, Identifiable, Sendable {
    // MARK: Lifecycle

    public init(id: String, page: Page, modifiedOn: Date) {
        self.id = id
        self.page = page
        self.modifiedOn = modifiedOn
    }

    // MARK: Public

    public let id: String

    public var page: Page
    public var modifiedOn: Date
}
