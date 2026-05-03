console.log('Hardware QA is gated: set MIGHTIER_HARDWARE_QA=1 and run the documented Mighty Air checklist.');

if (process.env.MIGHTIER_HARDWARE_QA !== '1') {
  process.exit(0);
}

console.error('No automated Mighty Air hardware harness is configured for this scaffold yet.');
process.exit(1);
