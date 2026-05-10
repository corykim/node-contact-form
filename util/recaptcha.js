    /*
    Validate a token via the google recaptcha API
*/

require("dotenv").config();
const axios = require('axios');

const validate = async function(token, data = {}) {
    const { remoteIP } = data;
    const secret = process.env.RECAPTCHA_SECRET_KEY;

    const formData = new URLSearchParams();
    formData.append('secret', secret);
    formData.append('response', token);
    if (remoteIP) formData.append('remoteip', remoteIP);

    return axios.post(
            'https://www.google.com/recaptcha/api/siteverify',
            formData,
            { headers: { 'Content-Type': 'application/x-www-form-urlencoded' } },
        )
        .then(function({ data }) {
            return data.success;
        }).catch(function(error) {
            console.error(error);
            return false;
        });
}

module.exports = {
    validate
}