import os
import random

output_dir = os.path.join('data', 'banking_10k')
os.makedirs(output_dir, exist_ok=True)

categories = {
    'loan_application': ['Home Loan', 'Auto Loan', 'Personal Loan', 'Education Loan', 'MSME Business Loan'],
    'customer_profile': ['HNI Premium Customer', 'Corporate Account', 'Salaried Account', 'Student Savings', 'NRI Account'],
    'kyc_verification': ['PAN-Aadhaar Linking', 'Video KYC Verification', 'Address Change Request', 'Re-KYC Audit'],
    'credit_card': ['Reward Point Redemption', 'Limit Enhancement', 'Fraud Transaction Dispute', 'Annual Fee Waiver'],
    'dispute_complaint': ['ATM Cash Non-Dispense', 'UPI Failed Transaction', 'Unauthorized Debit', 'NetBanking Lockout'],
    'investment_fd': ['Tax Saver FD', 'Recurring Deposit Sweep-In', 'Sovereign Gold Bond', 'Dmat Account Sync']
}

branches = ['Mumbai Fort Branch', 'Bengaluru MG Road', 'Delhi CP Branch', 'Hyderabad HITEC City', 'Chennai Mount Road', 'Kolkata Park Street']
statuses = ['APPROVED', 'PENDING VERIFICATION', 'UNDER AUDIT', 'FLAGGED FOR COMPLIANCE', 'RESOLVED']

print("Generating 10,000 banking files... Please wait.")

for i in range(1, 10001):
    cat_key, sub_topics = random.choice(list(categories.items()))
    sub = random.choice(sub_topics)
    branch = random.choice(branches)
    status = random.choice(statuses)
    cust_id = f'CUST-{random.randint(100000, 999999)}'
    acc_num = f'ACC-{random.randint(100000000, 999999999)}'
    amount = f'INR {random.randint(5000, 2500000):,}'

    doc_content = f'''DOCUMENT REF: DOC-2026-BANK-{i:05d}
CATEGORY: {cat_key.upper()}
SUB-CATEGORY: {sub}
CUSTOMER ID: {cust_id}
ACCOUNT NUMBER: {acc_num}
BRANCH LOCATION: {branch}
CURRENT STATUS: {status}

RECORD DETAILS & POLICY CASE SPECIFICATION:
1. Incident / Application Overview: Case record #{i:05d} initiated under {sub} guidelines at {branch}.
2. Associated Financial Value: Evaluated transaction / credit assessment limit set at {amount}.
3. Customer Communication History: Customer {cust_id} submitted verified identity documentation under standard banking regulations 2026.
4. Operational Compliance Note: Security protocol audit code SEC-{random.randint(100, 999)} passed with risk status: {status}.
5. Service Level Agreement (SLA): Mandatory resolution timeframe bounded within 48 business hours.
'''
    file_path = os.path.join(output_dir, f'{cat_key}_{i:05d}.txt')
    with open(file_path, 'w', encoding='utf-8') as f:
        f.write(doc_content)

print("SUCCESS: Created 10,000 Banking & Customer documents in data/banking_10k/")