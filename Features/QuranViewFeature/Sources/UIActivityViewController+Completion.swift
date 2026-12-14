//
//  UIActivityViewController+Completion.swift
//

import UIKit

extension UIActivityViewController {
    /// Calls `completion` once per presentation, when the sheet is done, with the activity the user picked and
    /// whether it completed.
    ///
    /// Since iOS 13, cancelling an activity's own UI, such as Mail's composer, reports that activity uncompleted
    /// while the sheet stays up, and the sheet reports again once it closes. Those interim reports are skipped.
    func setCompletionWhenDone(_ completion: @escaping (UIActivity.ActivityType?, Bool) -> Void) {
        var isDone = false
        completionWithItemsHandler = { activityType, completed, _, _ in
            guard !isDone, completed || activityType == nil else {
                return
            }
            isDone = true
            completion(activityType, completed)
        }
    }
}
