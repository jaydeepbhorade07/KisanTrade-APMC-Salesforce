 @isTest
private class AuctionBidTriggerTest {

    @testSetup
    static void setupTestData() {
        // 1. Create Test Commodity
        Commodity__c commodity = new Commodity__c(
            Name = 'Nashik Red Onion',
            Base_MSP_Rate__c = 1500
        );
        insert commodity;

        // 2. Create Test Lot Inward (Added Grade__c to pass Validation Rule)
        Lot_Inward__c lot = new Lot_Inward__c(
            Commodity__c = commodity.Id,
            Farmer_Name__c = 'Ramesh Patil',
            Farmer_Contact__c = '9876543210',
            Stated_Quantity__c = 50,
            Weighed_Quantity__c = 50,
            Grade__c = 'Grade A', // <--- FIX IS HERE
            Status__c = 'Ready for Auction'
        );
        insert lot;

        // 3. Create Multiple Bids for the Lot
        List<Auction_Bid__c> bids = new List<Auction_Bid__c>{
            new Auction_Bid__c(
                Lot_Inward__c = lot.Id,
                Trader_Name__c = 'Trader A',
                Bid_Amount_Per_Quintal__c = 2000
            ),
            new Auction_Bid__c(
                Lot_Inward__c = lot.Id,
                Trader_Name__c = 'Trader B',
                Bid_Amount_Per_Quintal__c = 2200
            )
        };
        insert bids;
    }

    @isTest
    static void testWinningBidSettlementLogic() {
        Auction_Bid__c winningBid = [SELECT Id, Lot_Inward__c, Is_Winning_Bid__c 
                                     FROM Auction_Bid__c 
                                     WHERE Trader_Name__c = 'Trader B' 
                                     LIMIT 1];

        Test.startTest();
        winningBid.Is_Winning_Bid__c = true;
        update winningBid;
        Test.stopTest();

        Auction_Bid__c losingBid = [SELECT Id, Status__c, Is_Winning_Bid__c 
                                    FROM Auction_Bid__c 
                                    WHERE Trader_Name__c = 'Trader A' 
                                    LIMIT 1];
        Assert.areEqual('Outbid', losingBid.Status__c, 'Losing bid should be marked as Outbid');
        Assert.isFalse(losingBid.Is_Winning_Bid__c, 'Losing bid must not be marked as winning');

        Settlement_Invoice__c invoice = [SELECT Id, Gross_Amount__c, Commission_Fee__c, Hamali_Charge__c, 
                                                Tolai_Charge__c, APMC_Cess__c, Farmer_Net_Payout__c, 
                                                Trader_Total_Payable__c, Payment_Status__c 
                                         FROM Settlement_Invoice__c 
                                         WHERE Lot_Inward__c = :winningBid.Lot_Inward__c 
                                         LIMIT 1];

        Assert.areEqual(110000, invoice.Gross_Amount__c, 'Gross amount mismatch');
        Assert.areEqual(5500, invoice.Commission_Fee__c, 'Commission fee mismatch');
        Assert.areEqual(500, invoice.Hamali_Charge__c, 'Hamali calculation mismatch');
        Assert.areEqual(250, invoice.Tolai_Charge__c, 'Tolai calculation mismatch');
        Assert.areEqual(1100, invoice.APMC_Cess__c, 'APMC Cess mismatch');
        Assert.areEqual(103750, invoice.Farmer_Net_Payout__c, 'Farmer net payout mismatch');
        Assert.areEqual(111100, invoice.Trader_Total_Payable__c, 'Trader total payable mismatch');
        Assert.areEqual('Unpaid', invoice.Payment_Status__c, 'Default payment status should be Unpaid');
    }

    @isTest
    static void testBulkLotSettlement() {
        Commodity__c comm = [SELECT Id FROM Commodity__c LIMIT 1];

        List<Lot_Inward__c> bulkLots = new List<Lot_Inward__c>();
        for (Integer i = 0; i < 20; i++) {
            bulkLots.add(new Lot_Inward__c(
                Commodity__c = comm.Id,
                Farmer_Name__c = 'Bulk Farmer ' + i,
                Stated_Quantity__c = 10,
                Weighed_Quantity__c = 10,
                Grade__c = 'Grade A', // <--- FIX IS HERE
                Status__c = 'Ready for Auction'
            ));
        }
        insert bulkLots;

        List<Auction_Bid__c> bulkBids = new List<Auction_Bid__c>();
        for (Lot_Inward__c lot : bulkLots) {
            bulkBids.add(new Auction_Bid__c(
                Lot_Inward__c = lot.Id,
                Trader_Name__c = 'Bulk Trader',
                Bid_Amount_Per_Quintal__c = 1800
            ));
        }
        insert bulkBids;

        Test.startTest();
        for (Auction_Bid__c bid : bulkBids) {
            bid.Is_Winning_Bid__c = true;
        }
        update bulkBids;
        Test.stopTest();

        List<Settlement_Invoice__c> generatedInvoices = [SELECT Id FROM Settlement_Invoice__c WHERE Trader_Name__c = 'Bulk Trader'];
        Assert.areEqual(20, generatedInvoices.size(), 'All 20 bulk invoices should be created');
    }
}