const express = require('express');
const cors    = require('cors');

const app = express();

app.use(cors());
app.use(express.json());

// Health check – used by Docker & Jenkins
app.get('/health', (req, res) => res.json({ status: 'ok' }));

const songsRoutes = require('./routes/songs');
app.use('/songs', songsRoutes);

const PORT = process.env.PORT || 3000;

app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
});
