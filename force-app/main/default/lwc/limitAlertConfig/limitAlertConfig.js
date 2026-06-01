import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { deleteRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAlerts from '@salesforce/apex/LimitAlertConfigController.getAlerts';
import getLimitTypes from '@salesforce/apex/LimitAlertConfigController.getLimitTypes';

const COLUMNS = [
    { label: 'Limit Type', fieldName: 'devplay__Limit_Type__c' },
    {
        label: 'Threshold %',
        fieldName: 'devplay__Threshold_Percentage__c',
        type: 'number',
        cellAttributes: { alignment: 'left' }
    },
    { label: 'Contact Email', fieldName: 'devplay__Contact_Email__c' },
    { label: 'Active', fieldName: 'devplay__Is_Active__c', type: 'boolean' },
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
    @wire(getLimitTypes) limitTypesWire;

    columns = COLUMNS;
    showModal = false;
    selectedRecordId;
    selectedLimitType = '';

    get hasAlerts() {
        return this.alerts.data && this.alerts.data.length > 0;
    }

    get modalTitle() {
        return this.selectedRecordId ? 'Edit Alert' : 'New Alert';
    }

    get limitTypeOptions() {
        if (this.limitTypesWire.data && this.limitTypesWire.data.length > 0) {
            return this.limitTypesWire.data.map(type => ({ label: type, value: type }));
        }
        return [];
    }

    get noLimitTypes() {
        return this.limitTypesWire.data != null && this.limitTypesWire.data.length === 0;
    }

    handleNew() {
        this.selectedRecordId = undefined;
        this.selectedLimitType = '';
        this.showModal = true;
    }

    handleLimitTypeChange(event) {
        this.selectedLimitType = event.detail.value;
    }

    handleSubmit(event) {
        event.preventDefault();
        const fields = event.detail.fields;
        fields['devplay__Limit_Type__c'] = this.selectedLimitType;
        this.template.querySelector('lightning-record-edit-form').submit(fields);
    }

    handleRowAction(event) {
        const action = event.detail.action;
        const row = event.detail.row;

        if (action.name === 'edit') {
            this.selectedRecordId = row.Id;
            this.selectedLimitType = row['devplay__Limit_Type__c'] || '';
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
        this.selectedLimitType = '';
        this.dispatchEvent(
            new ShowToastEvent({ title: 'Saved', message: 'Alert configuration saved.', variant: 'success' })
        );
        refreshApex(this.alerts);
    }

    handleCancel() {
        this.showModal = false;
        this.selectedRecordId = undefined;
        this.selectedLimitType = '';
    }
}
