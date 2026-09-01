public with sharing class AuctionController {
    
    @AuraEnabled
    public static String submitQuickBid(Id lotId, String traderName, Decimal bidAmount) {
        try {
            // बेसिक व्हॅलिडेशन
            if (String.isBlank(traderName)) {
                throw new AuraHandledException('व्यापाऱ्याचे नाव (Trader Name) देणे अनिवार्य आहे.');
            }
            if (bidAmount == null || bidAmount <= 0) {
                throw new AuraHandledException('बोलीची रक्कम शून्यापेक्षा जास्त असावी.');
            }

            // नवीन बोली तयार करणे
            Auction_Bid__c newBid = new Auction_Bid__c();
            newBid.Lot_Inward__c = lotId;
            newBid.Trader_Name__c = traderName;
            newBid.Bid_Amount_Per_Quintal__c = bidAmount;
            newBid.Status__c = 'Submitted';

            insert newBid;
            
            return 'Success';
        } catch (Exception e) {
            // फ्रंटएंडला एरर पाठवणे
            throw new AuraHandledException(e.getMessage());
        }
    }
}