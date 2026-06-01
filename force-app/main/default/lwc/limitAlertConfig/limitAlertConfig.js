import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { deleteRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAlerts from '@salesforce/apex/LimitAlertConfigController.getAlerts';

const COLUMNS = [
    { label: 'Limit Type', fieldName: 'Limit_Type__c' },
    {
        label: 'Threshold %',
        fieldName: 'Threshold_Percentage__c',
        type: 'number',
        cellAttributes: { alignment: 'left' }
    },
    { label: 'Contact Email', fieldName: 'Contact_Email__c' },
    { label: 'Active', fieldName: 'Is_Active__c', type: 'boolean' },
    {
        type: 'action',
        typeAttributes: {
            rowActions: [
                { label: 'Edit', name: 'edit' },
                { label: 'Delete', name: 'delete' }
            ]
        }
    }
];

export default class LimitAlertConfig extends LightningElement {
    @wire(getAlerts) alerts;
    columns = COLUMNS;
    showModal = false;
    selectedRecordId;

    get hasAlerts() {
        return this.alerts.data && this.alerts.data.length > 0;
    }

    get modalTitle() {
        return this.selectedRecordId ? 'Edit Alert' : 'New Alert';
    }

    handleNew() {
        this.selectedRecordId = undefined;
        this.showModal = true;
    }

    handleRowAction(event) {
        const action = event.detail.action;
        const row = event.detail.row;

        if (action.name === 'edit') {
            this.selectedRecordId = row.Id;
            this.showModal = true;
        } else if (action.name === 'delete') {
            deleteRecord(row.Id)
                .then(() => {
                    this.dispatchEvent(
                        new ShowToastEvent({ title: 'Deleted', message: 'Alert configuration removed.', variant: 'success' })
                    );
                    return refreshApex(this.alerts);
                })
                .catch(error => {
                    this.dispatchEvent(
                        new ShowToastEvent({
                            title: 'Error deleting alert',
                            message: error.body?.message ?? 'Unknown error',
                            variant: 'error'
                        })
                    );
                });
        }
    }

    handleSaveSuccess() {
        this.showModal = false;
        this.selectedRecordId = undefined;
        this.dispatchEvent(
            new ShowToastEvent({ title: 'Saved', message: 'Alert configuration saved.', variant: 'success' })
        );
        refreshApex(this.alerts);
    }

    handleCancel() {
        this.showModal = false;
        this.selectedRecordId = undefined;
    }
}
