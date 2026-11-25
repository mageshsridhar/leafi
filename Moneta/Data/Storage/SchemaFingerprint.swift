import Foundation
import SwiftData

/// A text summary of a schema's entities, attributes and relationships, used by
/// `SchemaFreezeTests` to catch edits to released schema versions (E-10).
enum SchemaFingerprint {
    /// Recorded when V1 was finalized. Never update this to make a test pass.
    static let v1 =
        "AccountRecord(accountID:String!,itemID:String,mask:Optional<String>?,name:String,officialName:Optional<String>?,subtype:Optional<String>?,type:String);" +
        "BudgetChangeRecord(amount:Optional<NSDecimal>?,mode:Optional<String>?,month:String,budget->BudgetRecord);" +
        "BudgetRecord(category:String!,startMonth:String,changes->BudgetChangeRecord);" +
        "CardSettingsRecord(accountID:String!,colorHex:Optional<String>?,countsTowardBudgets:Bool,nickname:Optional<String>?,sortOrder:Int);" +
        "PlaidItemRecord(createdAt:Date,cursor:Optional<String>?,institutionID:String,institutionName:String,itemID:String!,logoPNG:Optional<Data>?,needsAttention:Bool,primaryColorHex:Optional<String>?,recurringFetchedAt:Optional<Date>?);" +
        "RecurringEditRecord(isHidden:Bool,isTracked:Bool,kindOverride:Optional<String>?,streamID:String!);" +
        "RecurringStreamRecord(accountID:String,categoryDetailed:Optional<String>?,categoryPrimary:String,direction:String,frequency:String,lastAmount:NSDecimal,logoURL:Optional<String>?,merchantName:String,predictedNextDate:Optional<String>?,previousAmount:Optional<NSDecimal>?,status:String,streamID:String!);" +
        "TransactionEditRecord(categoryOverride:Optional<String>?,isExcluded:Bool,note:Optional<String>?,transactionID:String!);" +
        "TransactionRecord(accountID:String,amount:NSDecimal,authorizedDate:Optional<String>?,categoryDetailed:Optional<String>?,categoryPrimary:String,city:Optional<String>?,date:String,isPending:Bool,logoURL:Optional<String>?,merchantName:String,pendingTransactionID:Optional<String>?,region:Optional<String>?,transactionID:String!)"

    /// Recorded when V2 was finalized. Never update this to make a test pass.
    static let v2 =
        "AccountRecord(accountID:String!,itemID:String,mask:Optional<String>?,name:String,officialName:Optional<String>?,subtype:Optional<String>?,type:String);" +
        "BudgetChangeRecord(amount:Optional<NSDecimal>?,mode:Optional<String>?,month:String,budget->BudgetRecord);" +
        "BudgetRecord(category:String!,startMonth:String,changes->BudgetChangeRecord);" +
        "CardSettingsRecord(accountID:String!,colorHex:Optional<String>?,countsTowardBudgets:Bool,nickname:Optional<String>?,sortOrder:Int);" +
        "PlaidItemRecord(createdAt:Date,cursor:Optional<String>?,institutionID:String,institutionName:String,itemID:String!,logoPNG:Optional<Data>?,needsAttention:Bool,primaryColorHex:Optional<String>?,recurringFetchedAt:Optional<Date>?);" +
        "RecurringEditRecord(isHidden:Bool,isTracked:Bool,kindOverride:Optional<String>?,streamID:String!);" +
        "RecurringStreamRecord(accountID:String,categoryDetailed:Optional<String>?,categoryPrimary:String,direction:String,frequency:String,lastAmount:NSDecimal,logoURL:Optional<String>?,merchantName:String,predictedNextDate:Optional<String>?,previousAmount:Optional<NSDecimal>?,status:String,streamID:String!);" +
        "TransactionEditRecord(categoryOverride:Optional<String>?,isExcluded:Bool,note:Optional<String>?,transactionID:String!);" +
        "TransactionRecord(accountID:String,amount:NSDecimal,authorizedDate:Optional<String>?,authorizedDatetime:Optional<String>?,categoryDetailed:Optional<String>?,categoryPrimary:String,city:Optional<String>?,date:String,datetime:Optional<String>?,isPending:Bool,logoURL:Optional<String>?,merchantName:String,pendingTransactionID:Optional<String>?,region:Optional<String>?,transactionID:String!)"

    /// Recorded when V3 was finalized. Never update this to make a test pass.
    static let v3 =
        "AccountRecord(accountID:String!,itemID:String,mask:Optional<String>?,name:String,officialName:Optional<String>?,subtype:Optional<String>?,type:String);" +
        "BudgetChangeRecord(amount:Optional<NSDecimal>?,mode:Optional<String>?,month:String,budget->BudgetRecord);" +
        "BudgetRecord(category:String!,startMonth:String,changes->BudgetChangeRecord);" +
        "CardSettingsRecord(accountID:String!,colorHex:Optional<String>?,countsTowardBudgets:Bool,nickname:Optional<String>?,sortOrder:Int);" +
        "ManualCardRecord(cardID:String!,colorHex:String,createdAt:Date,mask:Optional<String>?,name:String,sortOrder:Int);" +
        "ManualTransactionRecord(accountID:String,amount:NSDecimal,categoryPrimary:String,createdAt:Date,date:String,merchantName:String,transactionID:String!);" +
        "PlaidItemRecord(createdAt:Date,cursor:Optional<String>?,institutionID:String,institutionName:String,itemID:String!,logoPNG:Optional<Data>?,needsAttention:Bool,primaryColorHex:Optional<String>?,recurringFetchedAt:Optional<Date>?);" +
        "RecurringEditRecord(isHidden:Bool,isTracked:Bool,kindOverride:Optional<String>?,streamID:String!);" +
        "RecurringStreamRecord(accountID:String,categoryDetailed:Optional<String>?,categoryPrimary:String,direction:String,frequency:String,lastAmount:NSDecimal,logoURL:Optional<String>?,merchantName:String,predictedNextDate:Optional<String>?,previousAmount:Optional<NSDecimal>?,status:String,streamID:String!);" +
        "TransactionEditRecord(categoryOverride:Optional<String>?,isExcluded:Bool,note:Optional<String>?,transactionID:String!);" +
        "TransactionRecord(accountID:String,amount:NSDecimal,authorizedDate:Optional<String>?,authorizedDatetime:Optional<String>?,categoryDetailed:Optional<String>?,categoryPrimary:String,city:Optional<String>?,date:String,datetime:Optional<String>?,isPending:Bool,logoURL:Optional<String>?,merchantName:String,pendingTransactionID:Optional<String>?,region:Optional<String>?,transactionID:String!)"

    static func of(_ version: any VersionedSchema.Type) -> String {
        Schema(versionedSchema: version).entities
            .sorted { $0.name < $1.name }
            .map { entity in
                let attributes = entity.attributes.map { "\($0.name):\($0.valueType)\($0.isOptional ? "?" : "")\($0.isUnique ? "!" : "")" }.sorted()
                let relationships = entity.relationships.map { "\($0.name)->\($0.destination)" }.sorted()
                return "\(entity.name)(\((attributes + relationships).joined(separator: ",")))"
            }
            .joined(separator: ";")
    }
}
