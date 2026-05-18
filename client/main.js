
async function loadSongs() {
    try {
        const response = await fetch('http://localhost:3000/songs');
        const songs = await response.json();

        console.log(songs);

        // You can integrate songs into your existing UI here
    } catch (error) {
        console.log(error);
    }
}

loadSongs();
