trigger AuctionBidTrigger on Auction_Bid__c (after update) {
    if (Trigger.isAfter && Trigger.isUpdate) {
        AuctionBidTriggerHandler.handleWinningBids(Trigger.new, Trigger.oldMap);
    }
}