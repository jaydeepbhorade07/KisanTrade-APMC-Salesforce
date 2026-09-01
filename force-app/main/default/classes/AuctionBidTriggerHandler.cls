public with sharing class AuctionBidTriggerHandler {

    public static void handleWinningBids(List<Auction_Bid__c> newBids, Map<Id, Auction_Bid__c> oldBidMap) {
        Set<Id> winningBidIds = new Set<Id>();
        Set<Id> targetLotIds = new Set<Id>();

        for (Auction_Bid__c bid : newBids) {
            Auction_Bid__c oldBid = (oldBidMap != null) ? oldBidMap.get(bid.Id) : null;
            
            // Check if bid was just marked as winning
            if (bid.Is_Winning_Bid__c && (oldBid == null || !oldBid.Is_Winning_Bid__c)) {
                winningBidIds.add(bid.Id);
                targetLotIds.add(bid.Lot_Inward__c);
            }
        }

        if (targetLotIds.isEmpty()) {
            return;
        }

        // 1. Fetch Lot Details with Commodity info for Calculations
        Map<Id, Lot_Inward__c> lotMap = new Map<Id, Lot_Inward__c>(
            [SELECT Id, Farmer_Name__c, Weighed_Quantity__c, Status__c 
             FROM Lot_Inward__c 
             WHERE Id IN :targetLotIds]
        );

        // 2. Reject other bids for the same winning lots
        List<Auction_Bid__c> bidsToUpdate = new List<Auction_Bid__c>();
        for (Auction_Bid__c existingBid : [SELECT Id, Status__c, Is_Winning_Bid__c, Lot_Inward__c 
                                           FROM Auction_Bid__c 
                                           WHERE Lot_Inward__c IN :targetLotIds 
                                           AND Id NOT IN :winningBidIds]) {
            existingBid.Status__c = 'Outbid';
            existingBid.Is_Winning_Bid__c = false;
            bidsToUpdate.add(existingBid);
        }

        // 3. Generate Settlement Invoices and Update Lot Status
        List<Settlement_Invoice__c> invoicesToInsert = new List<Settlement_Invoice__c>();
        List<Lot_Inward__c> lotsToUpdate = new List<Lot_Inward__c>();

        for (Auction_Bid__c winningBid : newBids) {
            if (winningBidIds.contains(winningBid.Id)) {
                Lot_Inward__c relatedLot = lotMap.get(winningBid.Lot_Inward__c);
                
                Decimal weight = (relatedLot != null && relatedLot.Weighed_Quantity__c != null) 
                                 ? relatedLot.Weighed_Quantity__c : 0;
                Decimal ratePerQuintal = (winningBid.Bid_Amount_Per_Quintal__c != null) 
                                         ? winningBid.Bid_Amount_Per_Quintal__c : 0;

                // Business Calculations
                Decimal grossAmount = ratePerQuintal * weight;
                Decimal commission = grossAmount * 0.05; // 5% Commission
                Decimal hamali = weight * 10;           // ₹10 per quintal
                Decimal tolai = weight * 5;             // ₹5 per quintal
                Decimal marketCess = grossAmount * 0.01; // 1% APMC Cess

                // FIX: Added marketCess for deduction and all charges for addition
                Decimal netPayout = grossAmount - (commission + hamali + tolai + marketCess);
                Decimal totalPayable = grossAmount + commission + hamali + tolai + marketCess;

                Settlement_Invoice__c invoice = new Settlement_Invoice__c();
                invoice.Lot_Inward__c = winningBid.Lot_Inward__c;
                invoice.Farmer_Name__c = relatedLot != null ? relatedLot.Farmer_Name__c : 'Unknown';
                invoice.Trader_Name__c = winningBid.Trader_Name__c;
                invoice.Gross_Amount__c = grossAmount;
                invoice.Commission_Fee__c = commission;
                invoice.Hamali_Charge__c = hamali;
                invoice.Tolai_Charge__c = tolai;
                invoice.APMC_Cess__c = marketCess;
                invoice.Farmer_Net_Payout__c = netPayout;
                invoice.Trader_Total_Payable__c = totalPayable;
                invoice.Payment_Status__c = 'Unpaid';

                invoicesToInsert.add(invoice);

                // Update Lot status to Auction Closed
                if (relatedLot != null) {
                    relatedLot.Status__c = 'Auction Closed';
                    lotsToUpdate.add(relatedLot);
                }
            }
        }

        // Perform DMLs outside loops
        if (!bidsToUpdate.isEmpty()) {
            update bidsToUpdate;
        }
        if (!invoicesToInsert.isEmpty()) {
            insert invoicesToInsert;
        }
        if (!lotsToUpdate.isEmpty()) {
            update lotsToUpdate;
        }
    }
}