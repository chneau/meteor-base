import puppeteer from 'puppeteer';

(async () => {
	let browser, page, message;

	try {
		browser = await puppeteer.launch({
			args: ['--no-sandbox', '--disable-setuid-sandbox', '--disable-dev-shm-usage'],
		});
		page = await browser.newPage();
		await page.goto('http://localhost/');

		await page.waitForSelector('button');
		await page.waitForFunction(() =>
			window.Meteor &&
			Meteor.status().connected &&
			document.querySelector('p')?.textContent.includes('0 times'),
		);

		await page.click('button');
		await page.click('button');
		await page.click('button');

		await page.waitForFunction(() => document.querySelector('p')?.textContent.includes('3 times'), { timeout: 5000 });
		const element = await page.$('p');
		message = await page.evaluate(element => element.textContent, element);
	} catch (error) {
		console.error(error);
	} finally {
		const testPassed = message === 'You\'ve pressed the button 3 times.';
		console.log((testPassed) ? `PASS: ${message}` : `FAIL: ${(message) ? message : '(no message displayed)'}`);

		if (process.env.TAKE_SCREENSHOT && browser) {
			await page.screenshot({path: './screenshot.png'});
		}

		if (browser) {
			await browser.close();
		}

		process.exit((testPassed) ? 0 : 1);
	}
})();
