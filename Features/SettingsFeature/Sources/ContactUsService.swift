//
//  ContactUsService.swift
//
//
//  Created by Mohamed Afifi on 2023-06-28.
//

import FeaturesSupport
import SafariServices
import SystemDependencies
import UIKit

struct ContactUsService {
    let bundle: SystemBundle

    @MainActor
    func contactUsController() -> UIViewController {
        let appDetails = AppSupportDetails.current(bundle: bundle).text
        let decodedAppDetails = appDetails.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
        let urlString = "https://docs.google.com/forms/d/e/1FAIpQLSduPT6DFmx2KGOS0I7khpww4FuvLGEDBlzKBhdw6dgIPU_6sg/viewform?entry.1440014003="
            + decodedAppDetails
        let url = URL(string: urlString)!
        return SFSafariViewController(url: url)
    }
}
