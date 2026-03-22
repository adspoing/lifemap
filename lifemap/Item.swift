//
//  Item.swift
//  lifemap
//
//  Created by 胡春望 on 22/3/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
