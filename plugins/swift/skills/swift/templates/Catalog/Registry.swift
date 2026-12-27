import ShopContent
import ShopUI
import SwiftUI

@MainActor let registry: [CatalogEntry] = [
    CatalogEntry("OrderRow", OrderRowExample.self) { example, log in
        OrderRow(content: example.content) { log("\($0)") }
    },
    CatalogEntry("OrdersPage", OrdersPageExample.self) { example, log in
        OrdersPage(content: example.content) { log("\($0)") }
    },
    CatalogEntry("AddressPage", AddressPageExample.self) { example, log in
        AddressPage(content: example.content) { log("\($0)") }
    },
    CatalogEntry("AddressFormView", AddressFormExample.self) { example, log in
        AddressFormView(form: example.content) { log("\($0)") }
    },
]
