import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import HEALTH_RATING_FIELD from '@salesforce/schema/Account.Health_Rating__c';
import LAST_EVALUATED_FIELD from '@salesforce/schema/Account.Health_Rating_Last_Evaluated__c';

const FIELDS = [HEALTH_RATING_FIELD, LAST_EVALUATED_FIELD];

export default class AccountHealthIndicator extends LightningElement {
    @api recordId;
    record;
    error;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredAccount(result) {
        this.record = undefined;
        this.error = undefined;
        if (result.data) { this.record = result.data; }
        else if (result.error) { this.error = result.error; }
    }

    get isLoading() { return !this.record && !this.error; }
    get healthRating() { return this.record ? getFieldValue(this.record, HEALTH_RATING_FIELD) : null; }
    get lastEvaluated() { return this.record ? getFieldValue(this.record, LAST_EVALUATED_FIELD) : null; }
    get hasRating() { return this.healthRating !== null && this.healthRating !== undefined; }
    get hasError() { return this.error !== undefined && this.error !== null; }
    get errorMessage() {
        if (!this.error) return '';
        if (Array.isArray(this.error.body)) return this.error.body.map((e) => e.message).join(', ');
        if (this.error.body && this.error.body.message) return this.error.body.message;
        return 'An unexpected error occurred while loading the Health Rating.';
    }
    get badgeClass() {
        const base = 'slds-badge slds-m-top_xx-small ';
        switch (this.healthRating) {
            case 'Good': return base + 'slds-theme_success';
            case 'Average': return base + 'slds-theme_warning';
            case 'At Risk': return base + 'slds-theme_error';
            default: return base;
        }
    }
}
