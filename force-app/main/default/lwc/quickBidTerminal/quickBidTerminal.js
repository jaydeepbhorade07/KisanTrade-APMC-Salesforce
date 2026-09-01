 import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import submitQuickBid from '@salesforce/apex/AuctionController.submitQuickBid';

export default class QuickBidTerminal extends LightningElement {
    @api recordId; // आपोआप लॉटचा आयडी घेईल
    traderName = '';
    bidAmount = null;

    handleNameChange(event) {
        this.traderName = event.target.value;
    }

    handleAmountChange(event) {
        this.bidAmount = event.target.value;
    }

    handleBidSubmit() {
        // बेसिक व्हॅलिडेशन
        if (!this.traderName || !this.bidAmount) {
            this.showToast('Error', 'कृपया व्यापाऱ्याचे नाव आणि बोलीची रक्कम दोन्ही भरा.', 'error');
            return;
        }

        // Apex ला कॉल
        submitQuickBid({ 
            lotId: this.recordId, 
            traderName: this.traderName, 
            bidAmount: this.bidAmount 
        })
        .then(result => {
            this.showToast('Success', 'बोली यशस्वीरीत्या नोंदवली गेली!', 'success');
            // फॉर्म क्लिअर करणे
            this.traderName = '';
            this.bidAmount = null;
        })
        .catch(error => {
            this.showToast('Error', error.body.message, 'error');
        });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: variant
            })
        );
    }
}